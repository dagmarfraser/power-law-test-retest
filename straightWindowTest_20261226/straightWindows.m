function s = straightWindows(X, Y, strokeId, half)
% straightWindows - Which samples sit at the centre of an exactly straight window?
%
% X, Y      positions as recorded (UIKit points), never mm: dividing by the scale rounds, and a slanted
%           line stops being exact. StimuliApp 1.9 records half points, on which the comparison is exact.
% strokeId  pen-down stroke labels (detectPenLifts); a window never crosses a lift
% half      half window in samples (20 for the 41-sample SG window at 240 Hz)
% s(i)      true if samples i-half..i+half all lie in one stroke and on one straight line. A window in
%           which the pen does not move at all counts as straight (it has no direction to bend).
X = X(:); Y = Y(:); n = numel(X); s = false(n, 1);
for u = unique(strokeId(:), 'stable')'
    seg = find(strokeId == u); m = numel(seg);
    if m < 2 * half + 1, continue; end
    dx = diff(X(seg)); dy = diff(Y(seg));
    mv = find(dx ~= 0 | dy ~= 0);                      % steps that move
    turn = zeros(m - 1, 1);                            % 1 at a moving step not parallel to the moving step before it
    if numel(mv) > 1
        turn(mv(2:end)) = dx(mv(1:end-1)) .* dy(mv(2:end)) ~= dy(mv(1:end-1)) .* dx(mv(2:end));
    end
    ct = cumsum(turn);
    first = nan(m - 1, 1); first(mv) = mv; first = fillmissing(first, 'next');   % first moving step at or after each step
    for i = half + 1 : m - half
        a = i - half; b = i + half - 1;                % steps inside the window
        f = first(a);
        s(seg(i)) = isnan(f) || f > b || ct(b) == ct(f);   % still, or no turn after the first moving step
    end
end
end
