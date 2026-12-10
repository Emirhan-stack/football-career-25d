import 'dart:typed_data';

/// Deterministic cross-platform PRNG using xoshiro128** (32-bit safe for VM & Web).
class Rng {
  final Uint32List _s = Uint32List(4);

  Rng(int seed) {
    var z = (seed & 0xFFFFFFFF) ^ 0x9E3779B9;
    for (var i = 0; i < 4; i++) {
      z = _splitMix32(z + 0x9E3779B9);
      _s[i] = z;
    }
    if ((_s[0] | _s[1] | _s[2] | _s[3]) == 0) {
      _s[0] = 0x12345678;
      _s[1] = 0x9ABCDEF0;
    }
  }

  /// Combines career seed, season, week, and team IDs into a deterministic match seed.
  static int deriveMatchSeed(
    int careerSeed,
    int season,
    int week,
    String homeId,
    String awayId,
  ) {
    var h = careerSeed & 0xFFFFFFFF;
    h = _fnvMix(h, season);
    h = _fnvMix(h, week);
    for (final code in homeId.codeUnits) {
      h = _fnvMix(h, code);
    }
    for (final code in awayId.codeUnits) {
      h = _fnvMix(h, code);
    }
    return h;
  }

  static int _fnvMix(int hash, int value) {
    final x = (hash ^ (value & 0xFFFFFFFF)) & 0xFFFFFFFF;
    return _imul32(x, 0x01000193);
  }

  static int _splitMix32(int x) {
    var z = x & 0xFFFFFFFF;
    z = _imul32(z ^ (z >>> 16), 0x85EBCA6B);
    z = _imul32(z ^ (z >>> 13), 0xC2B2AE35);
    return (z ^ (z >>> 16)) & 0xFFFFFFFF;
  }

  static int _imul32(int a, int b) {
    final aHi = (a >>> 16) & 0xFFFF;
    final aLo = a & 0xFFFF;
    final bHi = (b >>> 16) & 0xFFFF;
    final bLo = b & 0xFFFF;
    return ((aLo * bLo) + (((aHi * bLo + aLo * bHi) & 0xFFFF) << 16)) & 0xFFFFFFFF;
  }

  static int _rotl(int x, int k) {
    return ((x << k) | (x >>> (32 - k))) & 0xFFFFFFFF;
  }

  /// Next unsigned 32-bit integer.
  int nextUint32() {
    final s0 = _s[0];
    final s1 = _s[1];
    final result = _imul32(_rotl(_imul32(s1, 5), 7), 9);

    final t = (s1 << 9) & 0xFFFFFFFF;

    _s[2] ^= s0;
    _s[3] ^= s1;
    _s[1] ^= _s[2];
    _s[0] ^= _s[3];

    _s[2] ^= t;
    _s[3] = _rotl(_s[3], 11);

    return result & 0xFFFFFFFF;
  }

  /// Uniform double in [0.0, 1.0).
  double nextDouble() => nextUint32() / 4294967296.0;

  /// Integer in [0, max).
  int nextInt(int max) {
    if (max <= 0) return 0;
    return (nextDouble() * max).floor().clamp(0, max - 1);
  }

  /// Uniform double in [min, max).
  double range(double min, double max) => min + (max - min) * nextDouble();

  bool nextBool([double probability = 0.5]) => nextDouble() < probability;

  /// Approximate standard normal N(0, 1) using Box-Muller transform.
  double nextGaussian() {
    final u1 = (nextDouble()).clamp(1e-7, 1.0);
    final u2 = nextDouble();
    final mag = _sqrt(-2.0 * _ln(u1));
    return mag * _cos(6.283185307179586 * u2);
  }

  static double _sqrt(double v) => _dartMathSqrt(v);
  static double _ln(double v) => _dartMathLog(v);
  static double _cos(double v) => _dartMathCos(v);
}

// Local wrappers to keep imports tidy if extended.
double _dartMathSqrt(double x) {
  if (x <= 0) return 0;
  var g = x * 0.5;
  for (var i = 0; i < 8; i++) {
    g = 0.5 * (g + x / g);
  }
  return g;
}

double _dartMathLog(double x) {
  // High-precision natural log via range reduction + Taylor series
  var n = 0;
  var v = x;
  const ln2 = 0.6931471805599453;
  while (v > 1.5) {
    v *= 0.5;
    n++;
  }
  while (v < 0.75) {
    v *= 2.0;
    n--;
  }
  final y = (v - 1.0) / (v + 1.0);
  final y2 = y * y;
  var term = y;
  var sum = 0.0;
  for (var k = 1; k <= 15; k += 2) {
    sum += term / k;
    term *= y2;
  }
  return 2.0 * sum + n * ln2;
}

double _dartMathCos(double x) {
  const twoPi = 6.283185307179586;
  var a = x % twoPi;
  if (a > 3.141592653589793) a -= twoPi;
  final a2 = a * a;
  var res = 1.0;
  var term = 1.0;
  for (var i = 1; i <= 8; i++) {
    term *= -a2 / ((2 * i - 1) * (2 * i));
    res += term;
  }
  return res;
}
