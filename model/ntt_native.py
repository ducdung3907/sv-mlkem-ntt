import random


def bit_reverse(val: int, width: int) -> int:
    result = 0
    for _ in range(width):
        result = (result << 1) | (val & 1)
        val >>= 1
    return result


def mod_add(a: int, b: int, q: int) -> int:
    s = a + b
    return s - q if s >= q else s


def mod_sub(a: int, b: int, q: int) -> int:
    return a - b if a >= b else a + q - b


def div2_mod_q(x: int, q: int = 3329) -> int:
    return (x >> 1) + ((q + 1) >> 1) if (x & 1) else (x >> 1)


def barrett_params(q: int):
    k = 2 * q.bit_length()
    mu = (1 << k) // q
    return k, mu


def barrett_reduce(prod: int, q: int, k: int = None, mu: int = None) -> int:
    if k is None or mu is None:
        k, mu = barrett_params(q)
    q_est = (prod * mu) >> k
    r = prod - q_est * q
    return r - q if r >= q else r


def barrett_mul(a: int, b: int, q: int, k: int = None, mu: int = None) -> int:
    return barrett_reduce((a % q) * (b % q), q, k, mu)


def montgomery_params(q: int, r_bits: int = None):
    if q % 2 == 0:
        raise ValueError("Montgomery modulus q must be odd")
    if r_bits is None:
        r_bits = q.bit_length()
    r = 1 << r_bits
    if r <= q:
        raise ValueError("Montgomery radix R must exceed q")
    mask = r - 1
    q_neg_inv = pow(-q, -1, r)
    r2_mod_q = (r * r) % q
    return r_bits, mask, q_neg_inv, r2_mod_q


def montgomery_reduce(
    prod: int,
    q: int,
    r_bits: int = None,
    mask: int = None,
    q_neg_inv: int = None,
) -> int:
    if r_bits is None or mask is None or q_neg_inv is None:
        r_bits, mask, q_neg_inv, _ = montgomery_params(q, r_bits)
    m = ((prod & mask) * q_neg_inv) & mask
    t = (prod + m * q) >> r_bits
    return t - q if t >= q else t


def montgomery_mul(
    a: int,
    b: int,
    q: int,
    r_bits: int = None,
    mask: int = None,
    q_neg_inv: int = None,
) -> int:
    return montgomery_reduce(a * b, q, r_bits, mask, q_neg_inv)


def to_montgomery(a: int, q: int, r_bits: int = None) -> int:
    r_bits, mask, q_neg_inv, r2_mod_q = montgomery_params(q, r_bits)
    return montgomery_mul(a % q, r2_mod_q, q, r_bits, mask, q_neg_inv)


def from_montgomery(a_mont: int, q: int, r_bits: int = None) -> int:
    r_bits, mask, q_neg_inv, _ = montgomery_params(q, r_bits)
    return montgomery_reduce(a_mont, q, r_bits, mask, q_neg_inv)


def ntt(a, q, w):
    n = len(a)
    a_hat = [0] * n
    for j in range(n):
        total = 0
        for i in range(n):
            total += a[i] * pow(w, (i * j) % n, q)
        a_hat[j] = total % q
    return a_hat


def intt(a_hat, q, w):
    n = len(a_hat)
    w_inv = pow(w, -1, q)
    n_inv = pow(n, -1, q)
    a = [0] * n
    for i in range(n):
        total = 0
        for j in range(n):
            total += a_hat[j] * pow(w_inv, (i * j) % n, q)
        a[i] = (total * n_inv) % q
    return a


def _fast_transform(a, root, q):
    n = len(a)
    if n < 1:
        return []
    if n & (n - 1):
        raise ValueError("Transform length must be a power of two")
    if n == 1:
        return [a[0] % q]

    root_sq = (root * root) % q
    even = _fast_transform(a[0::2], root_sq, q)
    odd = _fast_transform(a[1::2], root_sq, q)
    out = [0] * n
    for j in range(n // 2):
        t = (odd[j] * pow(root, j, q)) % q
        out[j] = (even[j] + t) % q
        out[j + n // 2] = (even[j] - t) % q
    return out


def fast_ntt(a, q, w):
    return _fast_transform(a, w, q)


def fast_intt(a_hat, q, w):
    w_inv = pow(w, -1, q)
    n_inv = pow(len(a_hat), -1, q)
    return [(x * n_inv) % q for x in _fast_transform(a_hat, w_inv, q)]


def _iterative_transform(a, root, q, method="barrett", r_bits=None):
    if method not in ("mod", "barrett", "montgomery"):
        raise ValueError("Unsupported reduction method")
    n = len(a)
    if n <= 1:
        return [value % q for value in a]
    if n & (n - 1):
        raise ValueError("Transform length must be a power of two")

    if method == "barrett":
        k, mu = barrett_params(q)
    elif method == "montgomery":
        r_bits, mask, q_neg_inv, _ = montgomery_params(q, r_bits)

    bits = n.bit_length() - 1
    out = [0] * n
    for i, value in enumerate(a):
        out[bit_reverse(i, bits)] = value % q

    stage_size = 2
    while stage_size <= n:
        stage_root = pow(root, n // stage_size, q)
        if method == "montgomery":
            stage_root_m = to_montgomery(stage_root, q, r_bits)
            twiddle_init = to_montgomery(1, q, r_bits)
        half = stage_size // 2
        for start in range(0, n, stage_size):
            twiddle = twiddle_init if method == "montgomery" else 1
            for j in range(half):
                even = out[start + j]
                rhs = out[start + j + half]
                if method == "barrett":
                    odd = barrett_mul(rhs, twiddle, q, k, mu)
                    twiddle = barrett_mul(twiddle, stage_root, q, k, mu)
                elif method == "montgomery":
                    odd = montgomery_mul(rhs, twiddle, q, r_bits, mask, q_neg_inv)
                    twiddle = montgomery_mul(twiddle, stage_root_m, q, r_bits, mask, q_neg_inv)
                else:
                    odd = (rhs * twiddle) % q
                    twiddle = (twiddle * stage_root) % q
                out[start + j] = mod_add(even, odd, q)
                out[start + j + half] = mod_sub(even, odd, q)
        stage_size *= 2
    return out


def hardware_transform_reference_model(a, q, w, method="barrett", r_bits=None):
    return _iterative_transform(a, w, q, method=method, r_bits=r_bits)


def hardware_inverse_transform_reference_model(a_hat, q, w, method="barrett", r_bits=None):
    out = _iterative_transform(a_hat, pow(w, -1, q), q, method=method, r_bits=r_bits)
    n_inv = pow(len(a_hat), -1, q)
    if method == "barrett":
        k, mu = barrett_params(q)
        return [barrett_mul(x, n_inv, q, k, mu) for x in out]
    if method == "montgomery":
        r_bits, mask, q_neg_inv, _ = montgomery_params(q, r_bits)
        n_inv_m = to_montgomery(n_inv, q, r_bits)
        return [montgomery_mul(x, n_inv_m, q, r_bits, mask, q_neg_inv) for x in out]
    return [(x * n_inv) % q for x in out]


def generate_mlkem_zetas_rom(n=256, q=3329, w=17, method="barrett", r_bits=None):
    if method not in ("mod", "barrett", "montgomery"):
        raise ValueError("Unsupported reduction method")
    index_bits = n.bit_length() - 2
    zetas = [pow(w, bit_reverse(i, index_bits), q) for i in range(n // 2)]
    if method == "montgomery":
        return [to_montgomery(z, q, r_bits) for z in zetas]
    return zetas


def mlkem_ntt(a, q=3329, w=17, method="barrett", r_bits=None):
    if method not in ("mod", "barrett", "montgomery"):
        raise ValueError("Unsupported reduction method")
    n = len(a)
    if n < 1:
        return []
    if n & (n - 1):
        raise ValueError("ML-KEM NTT length must be a power of two")

    out = [value % q for value in a]
    index_bits = n.bit_length() - 2
    if index_bits < 1:
        return out

    if method == "barrett":
        k, mu = barrett_params(q)
    elif method == "montgomery":
        r_bits, mask, q_neg_inv, _ = montgomery_params(q, r_bits)

    zetas = generate_mlkem_zetas_rom(n, q, w, method=method, r_bits=r_bits)
    i = 1
    length = n // 2
    while length >= 2:
        for start in range(0, n, 2 * length):
            zeta = zetas[i]
            i += 1
            for j in range(start, start + length):
                rhs = out[j + length]
                if method == "barrett":
                    t = barrett_mul(zeta, rhs, q, k, mu)
                elif method == "montgomery":
                    t = montgomery_mul(zeta, rhs, q, r_bits, mask, q_neg_inv)
                else:
                    t = (zeta * rhs) % q
                u = out[j]
                out[j + length] = mod_sub(u, t, q)
                out[j] = mod_add(u, t, q)
        length //= 2
    return out


def mlkem_intt(a_hat, q=3329, w=17, method="barrett", stage_div2=False, r_bits=None):
    if method not in ("mod", "barrett", "montgomery"):
        raise ValueError("Unsupported reduction method")
    n = len(a_hat)
    if n < 1:
        return []
    if n & (n - 1):
        raise ValueError("ML-KEM INTT length must be a power of two")

    out = [value % q for value in a_hat]
    index_bits = n.bit_length() - 2
    if index_bits < 1:
        return out

    if method == "barrett":
        k, mu = barrett_params(q)
    elif method == "montgomery":
        r_bits, mask, q_neg_inv, _ = montgomery_params(q, r_bits)

    zetas = generate_mlkem_zetas_rom(n, q, w, method=method, r_bits=r_bits)
    i = (n // 2) - 1
    length = 2
    while length <= n // 2:
        for start in range(0, n, 2 * length):
            zeta = zetas[i]
            i -= 1
            for j in range(start, start + length):
                u_in = out[j]
                v_in = out[j + length]
                u = mod_add(u_in, v_in, q)
                diff = mod_sub(v_in, u_in, q)
                if method == "barrett":
                    v = barrett_mul(zeta, diff, q, k, mu)
                elif method == "montgomery":
                    v = montgomery_mul(zeta, diff, q, r_bits, mask, q_neg_inv)
                else:
                    v = (zeta * diff) % q
                if stage_div2:
                    out[j] = div2_mod_q(u, q)
                    out[j + length] = div2_mod_q(v, q)
                else:
                    out[j] = u
                    out[j + length] = v
        length *= 2

    if stage_div2:
        return out

    scale = pow(n // 2, -1, q)
    if method == "barrett":
        return [barrett_mul(x, scale, q, k, mu) for x in out]
    if method == "montgomery":
        scale_m = to_montgomery(scale, q, r_bits)
        return [montgomery_mul(x, scale_m, q, r_bits, mask, q_neg_inv) for x in out]
    return [(x * scale) % q for x in out]


def mlkem_multiply_ntts(a_hat, b_hat, q=3329, w=17, method="barrett", r_bits=None):
    if method not in ("mod", "barrett", "montgomery"):
        raise ValueError("Unsupported reduction method")
    n = len(a_hat)
    if n != len(b_hat) or n < 2 or (n & (n - 1)):
        raise ValueError("Inputs must have equal power-of-two lengths >= 2")

    if method == "barrett":
        k, mu = barrett_params(q)
    elif method == "montgomery":
        r_bits, mask, q_neg_inv, r2_mod_q = montgomery_params(q, r_bits)

    index_bits = n.bit_length() - 2
    c_hat = [0] * n
    for i in range(n // 2):
        gamma = pow(w, 2 * bit_reverse(i, index_bits) + 1, q)
        a0, a1 = a_hat[2 * i] % q, a_hat[2 * i + 1] % q
        b0, b1 = b_hat[2 * i] % q, b_hat[2 * i + 1] % q

        if method == "barrett":
            b1_gamma = barrett_mul(b1, gamma, q, k, mu)
            c0 = mod_add(barrett_mul(a0, b0, q, k, mu), barrett_mul(a1, b1_gamma, q, k, mu), q)
            c1 = mod_add(barrett_mul(a0, b1, q, k, mu), barrett_mul(a1, b0, q, k, mu), q)
        elif method == "montgomery":
            gamma_m = to_montgomery(gamma, q, r_bits)
            a0_m = montgomery_mul(a0, r2_mod_q, q, r_bits, mask, q_neg_inv)
            a1_m = montgomery_mul(a1, r2_mod_q, q, r_bits, mask, q_neg_inv)
            b1_gamma = montgomery_mul(b1, gamma_m, q, r_bits, mask, q_neg_inv)
            c0 = mod_add(
                montgomery_mul(a0_m, b0, q, r_bits, mask, q_neg_inv),
                montgomery_mul(a1_m, b1_gamma, q, r_bits, mask, q_neg_inv),
                q,
            )
            c1 = mod_add(
                montgomery_mul(a0_m, b1, q, r_bits, mask, q_neg_inv),
                montgomery_mul(a1_m, b0, q, r_bits, mask, q_neg_inv),
                q,
            )
        else:
            c0 = (a0 * b0 + a1 * b1 * gamma) % q
            c1 = (a0 * b1 + a1 * b0) % q

        c_hat[2 * i] = c0
        c_hat[2 * i + 1] = c1
    return c_hat


def schoolbook_negacyclic_mul(a, b, q):
    n = len(a)
    res = [0] * n
    for i in range(n):
        for j in range(n):
            if i + j < n:
                res[i + j] = (res[i + j] + a[i] * b[j]) % q
            else:
                res[i + j - n] = (res[i + j - n] - a[i] * b[j]) % q
    return res


def run_tests():
    rng = random.Random(0)
    cyclic_params = ((5, 4, 2), (17, 8, 2), (41, 8, 3), (97, 16, 8))
    methods = ("mod", "barrett", "montgomery")

    for q, n, w in cyclic_params:
        for _ in range(30):
            values = [rng.randrange(q) for _ in range(n)]
            expected = ntt(values, q, w)
            assert fast_ntt(values, q, w) == expected
            assert intt(expected, q, w) == values
            assert fast_intt(expected, q, w) == values
            for method in methods:
                assert hardware_transform_reference_model(values, q, w, method=method) == expected
                assert hardware_inverse_transform_reference_model(expected, q, w, method=method) == values

    mlkem_params = cyclic_params + ((3329, 256, 17),)
    for q, n, w in mlkem_params:
        trials = 10 if n == 256 else 30
        for _ in range(trials):
            a = [rng.randrange(q) for _ in range(n)]
            b = [rng.randrange(q) for _ in range(n)]
            ref_prod = schoolbook_negacyclic_mul(a, b, q)
            ref_hat = mlkem_ntt(a, q, w, method="mod")

            for method in methods:
                a_hat = mlkem_ntt(a, q, w, method=method)
                b_hat = mlkem_ntt(b, q, w, method=method)
                assert a_hat == ref_hat
                assert mlkem_intt(a_hat, q, w, method=method, stage_div2=False) == a
                assert mlkem_intt(a_hat, q, w, method=method, stage_div2=True) == a
                c_hat = mlkem_multiply_ntts(a_hat, b_hat, q, w, method=method)
                assert mlkem_intt(c_hat, q, w, method=method, stage_div2=True) == ref_prod

            if q == 3329:
                a_hat_16 = mlkem_ntt(a, q, w, method="montgomery", r_bits=16)
                b_hat_16 = mlkem_ntt(b, q, w, method="montgomery", r_bits=16)
                assert a_hat_16 == ref_hat
                c_hat_16 = mlkem_multiply_ntts(a_hat_16, b_hat_16, q, w, method="montgomery", r_bits=16)
                assert mlkem_intt(c_hat_16, q, w, method="montgomery", stage_div2=True, r_bits=16) == ref_prod

    boundary_vals = (0, 1, 2, 1664, 1665, 3327, 3328)
    for x in boundary_vals:
        for y in boundary_vals:
            expected_xy = (x * y) % 3329
            assert barrett_mul(x, y, 3329) == expected_xy
            for rb in (12, 16):
                xm = to_montgomery(x, 3329, rb)
                ym = to_montgomery(y, 3329, rb)
                assert from_montgomery(montgomery_mul(xm, ym, 3329, rb), 3329, rb) == expected_xy

    print("ALL TESTS PASSED")


if __name__ == "__main__":
    run_tests()
