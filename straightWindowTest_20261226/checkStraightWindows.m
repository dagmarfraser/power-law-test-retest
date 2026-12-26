% checkStraightWindows - straightWindows against brute force (SVD-free exact cross products) on made-up integer paths
here = fileparts(mfilename('fullpath')); addpath(here); rng(1, 'twister'); nBad = 0; nTrue = 0; nAll = 0;
for c = 1:400
    n = 120; ang = randi(4); base = [1 0; 0 1; 2 1; -1 3];
    p = cumsum(randi([-1 2], n, 1) .* base(ang, :));                 % along one line, with pauses and reversals
    for b = 1:randi([0 3]), j = randi(n); p(j:end, :) = p(j:end, :) + randi([-1 1], 1, 2); end
    st = 1 + ((1:n)' > randi([50 130]));
    s = straightWindows(p(:, 1), p(:, 2), st, 20); r = false(n, 1);
    for i = 21:n - 20
        w = i-20:i+20; if any(st(w) ~= st(i)), continue; end
        q = p(w, :) - p(w(1), :); k = find(any(q ~= 0, 2), 1);
        r(i) = isempty(k) || all(q(:, 1) * q(k, 2) == q(:, 2) * q(k, 1));
    end
    nBad = nBad + nnz(r ~= s); nTrue = nTrue + nnz(r); nAll = nAll + n;
end
fprintf('checkStraightWindows: %d samples, %d straight by brute force, %d disagreements\n', nAll, nTrue, nBad);
assert(nBad == 0);
