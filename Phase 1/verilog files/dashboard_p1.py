import os
import re
import numpy as np
import pandas as pd
import pyqtgraph as pg
from pyqtgraph.Qt import QtWidgets, QtCore

CAPTURE_DIR = r"C:\ila_captures"
SCALE        = 128      # Q6.7
BITS         = 13
TRIG         = 50       # matches TRIGGER_POSITION in Tcl
WINDOW       = 6000     # rolling view width in samples
COUNTER_BITS = 16       # spike_counter width

def to_signed(val, bits=BITS):
    if val >= (1 << (bits - 1)):
        val -= (1 << bits)
    return val

def parse_csv(path):
    with open(path) as f:
        lines = f.readlines()

    header_idx = 0
    for i, line in enumerate(lines):
        if any(s in line for s in ['Vmem', 'syn_in', 'Sample', 'spike']):
            header_idx = i
            break

    df = pd.read_csv(path, skiprows=header_idx)

    if not hasattr(parse_csv, '_printed'):
        print("CSV columns:", df.columns.tolist())
        parse_csv._printed = True

    def get_col(name):
        matches = [c for c in df.columns if name in c]
        if not matches:
            raise KeyError(f"'{name}' not found in {df.columns.tolist()}")
        return df[matches[0]]
    
    
    def parse_vals(series, bits=BITS):
        out = []
        for v in series:
            try:
                out.append(to_signed(int(str(v), 0), bits) / SCALE)
            except:
                out.append(0.0)
        return np.array(out)

    def parse_raw(series, bits=BITS):
        """Parse without Q6.7 scaling — for counters and bit fields."""
        out = []
        for v in series:
            try:
                s = str(v).strip()
                if s.startswith('0x') or s.startswith('0X'):
                    val = int(s, 16)
                else:
                    val = int(s, 10)   # decimal, leading zeros are fine
                out.append(val & ((1 << bits) - 1))
            except:
                out.append(0)
        return np.array(out)
    

    vmem   = parse_vals(get_col('Vmem0'))
    vth    = parse_vals(get_col('Vth0'))
    syn    = parse_vals(get_col('syn_in0'))

    # spike_out is 4-bit; extract bit 0
    spike_raw = parse_raw(get_col('spike_out'), bits=4)
    spike0    = (spike_raw & 1).astype(np.uint8)

    # spike_count_probe: take last value in capture (most recent count)
    try:
        counts    = parse_raw(get_col('spike_count_probe'), bits=16)
        last_count = int(counts[-1])
    except KeyError:
        last_count = None   # not in bitstream yet — graceful fallback

    return vmem, vth, syn, spike0, last_count


class Dashboard:
    def __init__(self):
        self.app = QtWidgets.QApplication([])
        self.win = pg.GraphicsLayoutWidget(title="LIF Neuron — Live Dashboard")
        self.win.resize(1300, 950)
        self.win.setBackground('k')
        pg.setConfigOptions(antialias=True)

        # ── Plot 1: Vmem + Vth ──────────────────────────────────────────
        self.p1 = self.win.addPlot(title="Membrane Potential vs Threshold")
        self.p1.setLabel('left', 'Q6.7')
        self.p1.setLabel('bottom', 'Sample')
        self.p1.addLegend()
        self.p1.showGrid(x=True, y=True, alpha=0.3)
        self.c_vmem = self.p1.plot(name='Vmem0',
                                   pen=pg.mkPen('#4fc3f7', width=1.5))
        self.c_vth  = self.p1.plot(name='Vth0',
                                   pen=pg.mkPen('#ef5350', width=1.5,
                                                style=QtCore.Qt.DashLine))
        self.win.nextRow()

        # ── Plot 2: spike_out[0] ────────────────────────────────────────
        self.p2 = self.win.addPlot(title="spike_out[0]")
        self.p2.setLabel('left', '0 / 1')
        self.p2.setLabel('bottom', 'Sample')
        self.p2.setXLink(self.p1)
        self.p2.setYRange(-0.1, 1.1)
        self.p2.showGrid(x=True, y=True, alpha=0.3)
        self.c_spk = self.p2.plot(name='spike_out[0]',
                                   pen=pg.mkPen('#ffa726', width=1.5,
                                                style=QtCore.Qt.SolidLine),
                                   stepMode=False)
        self.win.nextRow()

        # ── Plot 3: ISI over time ────────────────────────────────────────
        self.p3 = self.win.addPlot(title="Average ISI over time (adaptation)")
        self.p3.setLabel('left', 'ISI (ms)')
        self.p3.setLabel('bottom', 'Capture #')
        self.p3.setXLink(self.p1)
        self.p3.setLabel('bottom', 'Sample')
        self.p3.showGrid(x=True, y=True, alpha=0.3)
        self.c_isi = self.p3.plot(name='avg ISI',
                                   pen=None,
                                   symbol='o',
                                   symbolPen=pg.mkPen('#ab47bc'),
                                   symbolBrush=pg.mkBrush('#ab47bc'),
                                   symbolSize=6)
        self.win.nextRow()

        # ── Plot 4: syn_in0 ──────────────────────────────────────────────
        self.p4 = self.win.addPlot(title="syn_in0 (scaled ADC input)")
        self.p4.setLabel('left', 'Q6.7')
        self.p4.setLabel('bottom', 'Sample')
        self.p4.setXLink(self.p1)
        self.p4.showGrid(x=True, y=True, alpha=0.3)
        self.c_syn = self.p4.plot(name='syn_in0',
                                   pen=pg.mkPen('#66bb6a', width=1.5))

        # Spike markers on p1
        self.spike_markers = []
        self.win.show()

        # ── Waveform buffers ─────────────────────────────────────────────
        self.all_vmem  = np.array([])
        self.all_vth   = np.array([])
        self.all_syn   = np.array([])
        self.all_spike = np.array([], dtype=np.uint8)

        # ── ISI tracking ─────────────────────────────────────────────────
        self.isi_captures   = []   # capture index
        self.isi_values     = []   # avg ISI in ms
        self.last_count     = None
        self.last_ts_ms     = None

        self.seen       = set()
        self.n_captures = 0

        # ── Poll timer ───────────────────────────────────────────────────
        self.timer = QtCore.QTimer()
        self.timer.timeout.connect(self.poll)
        self.timer.start(300)

    # ─────────────────────────────────────────────────────────────────────
    def _flush(self):
        """Clear waveform buffers when they grow too large."""
        print("Flushing waveform buffers (>50k samples)...")
        self.all_vmem  = np.array([])
        self.all_vth   = np.array([])
        self.all_syn   = np.array([])
        self.all_spike = np.array([], dtype=np.uint8)
        for line in self.spike_markers:
            self.p1.removeItem(line)
        self.spike_markers.clear()
        # Note: ISI buffers are NOT flushed — ISI history should persist

    # ─────────────────────────────────────────────────────────────────────
    def poll(self):
        if len(self.all_vmem) > 50000:
            self._flush()

        try:
            new = sorted([
                f for f in os.listdir(CAPTURE_DIR)
                if f.endswith('.csv') and f not in self.seen
            ])
            for fname in new:
                path = os.path.join(CAPTURE_DIR, fname)
                try:
                    vmem, vth, syn, spike0, last_count = parse_csv(path)

                    # ── Timestamp from filename ───────────────────────────
                    m = re.search(r'_(\d+)\.csv$', fname)
                    ts_ms = int(m.group(1)) if m else None

                    # ── ISI calculation ───────────────────────────────────
                    if (last_count is not None
                            and self.last_count is not None
                            and ts_ms is not None
                            and self.last_ts_ms is not None):

                        # Handle 16-bit counter overflow
                        delta_count = (last_count - self.last_count) % (1 << 16)
                        elapsed_ms  = ts_ms - self.last_ts_ms

                        if delta_count > 0 and elapsed_ms > 0:
                            avg_isi_ms = elapsed_ms / delta_count
                            self.isi_captures.append(self.n_captures * 1024 + TRIG)
                            self.isi_values.append(avg_isi_ms)
                            print(f"  ISI: {avg_isi_ms:.1f} ms "
                                  f"({delta_count} spikes in {elapsed_ms} ms)")
                        elif delta_count == 0:
                            print(f"  ISI: no spikes in this window")

                    self.last_count  = last_count
                    self.last_ts_ms  = ts_ms

                    # ── Append waveform buffers ───────────────────────────
                    offset = len(self.all_vmem)
                    self.all_vmem  = np.concatenate([self.all_vmem,  vmem])
                    self.all_vth   = np.concatenate([self.all_vth,   vth])
                    self.all_syn   = np.concatenate([self.all_syn,   syn])
                    self.all_spike = np.concatenate([self.all_spike, spike0])

                    self.seen.add(fname)
                    self.n_captures += 1

                    if os.path.exists(path):
                        os.remove(path)

                    # Trigger position marker on p1
                    line = pg.InfiniteLine(
                        pos=offset + TRIG, angle=90,
                        pen=pg.mkPen('#ffffff', width=1,
                                     style=QtCore.Qt.DotLine)
                    )
                    self.p1.addItem(line)
                    self.spike_markers.append(line)

                    self.redraw()
                    print(f"[{self.n_captures}] {fname} | "
                          f"Vth@trig: {vth[TRIG]:.3f} | "
                          f"syn@trig: {syn[TRIG]:.3f} | "
                          f"count: {last_count}")

                except Exception as e:
                    print(f"Parse error {fname}: {e}")

        except Exception as e:
            print(f"Poll error: {e}")

    # ─────────────────────────────────────────────────────────────────────
    def redraw(self):
        n = len(self.all_vmem)
        if n == 0:
            return
        x = np.arange(n)

        self.c_vmem.setData(x, self.all_vmem)
        self.c_vth.setData(x, self.all_vth)
        self.c_spk.setData(x, self.all_spike.astype(float))
        self.c_syn.setData(x, self.all_syn)

        # ISI plot uses capture index as x-axis
        if self.isi_captures:
            self.c_isi.setData(self.isi_captures, self.isi_values)

        self.p1.setXRange(max(0, n - WINDOW), n, padding=0)

    # ─────────────────────────────────────────────────────────────────────
    def run(self):
        self.app.exec_()


if __name__ == '__main__':
    if not os.path.exists(CAPTURE_DIR):
        os.makedirs(CAPTURE_DIR)
    d = Dashboard()
    d.run()