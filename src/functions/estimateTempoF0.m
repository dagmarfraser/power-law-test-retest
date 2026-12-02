function f0 = estimateTempoF0(x, y, fs)
% estimateTempoF0 - Tempo of one tracing trial: dominant repetition frequency (Hz) of pen position
%
% Copied unchanged in logic from estimateF0_local in the companion simulation project
% (PowerLawSimulationPreReg/src/runLoopClosureFftnoise_v027.m, line 1283), so
% this paper and the companion simulation paper quote one tempo definition. Linear-detrended x and y,
% zero-padded FFT (4N, next power of 2), peak in 0.1-5 Hz on each axis. If the
% two peaks agree within 20% their mean is used, otherwise the peak of the
% stronger axis. Frequency only: no scale constant is involved.
%
% INPUTS  x, y  position samples on a uniform clock (any unit); fs  sampling rate (Hz)
% OUTPUT  f0    tempo in Hz (cycles per second)
% FAILS LOUDLY on fewer than 2*fs samples (under 2 s cannot resolve 0.1-5 Hz orbits).
%
% d.s.fraser@bham.ac.uk

arguments
    x (:,1) double {mustBeFinite}
    y (:,1) double {mustBeFinite}
    fs (1,1) double {mustBePositive}
end
assert(numel(x) == numel(y), 'estimateTempoF0:size', 'x and y differ in length (%d vs %d).', numel(x), numel(y));
assert(numel(x) >= 2*fs, 'estimateTempoF0:tooShort', '%d samples (< 2 s at %g Hz): tempo not resolvable.', numel(x), fs);
N = numel(x); nfft = 2^nextpow2(4*N);
Xf = abs(fft(detrend(x, 'linear'), nfft));
Yf = abs(fft(detrend(y, 'linear'), nfft));
fAx = (0:nfft-1)' * fs / nfft;
band = fAx > 0.1 & fAx < 5; idx = find(band);
[pX, kX] = max(Xf(band)); [pY, kY] = max(Yf(band));
f0x = fAx(idx(kX)); f0y = fAx(idx(kY));
if abs(f0x - f0y) / max(f0x, 0.01) < 0.2
    f0 = mean([f0x, f0y]);
elseif pX > pY
    f0 = f0x;
else
    f0 = f0y;
end
end
