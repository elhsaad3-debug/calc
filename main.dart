import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() => runApp(const CalcApp());

const bg = Color(0xFF10262B);
const numKey = Color(0xFF1E3B42);
const sciKey = Color(0xFF16323A);
const opKey = Color(0xFF2F6F73);
const accent = Color(0xFFF2B134);

class CalcApp extends StatelessWidget {
  const CalcApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Calculatrice scientifique',
        theme: ThemeData.dark(useMaterial3: true)
            .copyWith(scaffoldBackgroundColor: bg),
        home: const CalcScreen(),
      );
}

/// Recursive descent parser
class Parser {
  Parser(this.s, this.degrees, this.ans);
  final String s;
  final bool degrees;
  final double ans;
  int i = 0;

  static const funcs = [
    'asin(', 'acos(', 'atan(', 'sin(', 'cos(', 'tan(', 'ln(', 'log(', '√('
  ];

  bool eat(String t) {
    if (s.startsWith(t, i)) {
      i += t.length;
      return true;
    }
    return false;
  }

  double parse() {
    final v = expr();
    if (i != s.length || !v.isFinite) throw const FormatException();
    return v;
  }

  double expr() {
    var v = term();
    while (true) {
      if (eat('+')) {
        v += term();
      } else if (eat('−')) {
        v -= term();
      } else {
        return v;
      }
    }
  }

  bool get startsValue =>
      i < s.length && RegExp(r'[0-9.(πeA√a-z]').hasMatch(s[i]);

  double term() {
    var v = unary();
    while (true) {
      if (eat('×')) {
        v *= unary();
      } else if (eat('÷')) {
        v /= unary();
      } else if (startsValue) {
        v *= power(); // 2π, 3(4+1)
      } else {
        return v;
      }
    }
  }

  double unary() => eat('−') ? -unary() : power();

  double power() {
    var v = primary();
    while (true) {
      if (eat('!')) {
        v = factorial(v);
      } else if (eat('%')) {
        v /= 100;
      } else {
        break;
      }
    }
    if (eat('^')) v = math.pow(v, unary()).toDouble();
    return v;
  }

  double primary() {
    for (final f in funcs) {
      if (eat(f)) {
        final x = expr();
        if (!eat(')') && i != s.length) throw const FormatException();
        return apply(f, x);
      }
    }
    if (eat('(')) {
      final v = expr();
      if (!eat(')') && i != s.length) throw const FormatException();
      return v;
    }
    if (eat('π')) return math.pi;
    if (eat('Ans')) return ans;
    if (eat('e')) return math.e;
    final m = RegExp(r'\d*\.?\d*').matchAsPrefix(s, i)!;
    i = m.end;
    return double.parse(m[0]!);
  }

  double apply(String f, double x) {
    final k = degrees ? math.pi / 180 : 1.0;
    double clean(double v) => v.abs() < 1e-12 ? 0 : v;
    switch (f) {
      case 'sin(':
        return clean(math.sin(x * k));
      case 'cos(':
        return clean(math.cos(x * k));
      case 'tan(':
        if (clean(math.cos(x * k)) == 0) throw const FormatException();
        return clean(math.tan(x * k));
      case 'asin(':
        return math.asin(x) / k;
      case 'acos(':
        return math.acos(x) / k;
      case 'atan(':
        return math.atan(x) / k;
      case 'ln(':
        return math.log(x);
      case 'log(':
        return math.log(x) / math.ln10;
      default:
        return math.sqrt(x);
    }
  }

  double factorial(double n) {
    if (n < 0 || n > 170 || n != n.roundToDouble()) {
      throw const FormatException();
    }
    var r = 1.0;
    for (var k = 2; k <= n; k++) {
      r *= k;
    }
    return r;
  }
}

String format(double v) {
  if (v == 0) return '0';
  var t = v.toStringAsPrecision(12);
  final parts = t.split('e');
  var m = parts[0];
  if (m.contains('.')) {
    m = m.replaceFirst(RegExp(r'\.?0+$'), '');
  }
  t = parts.length > 1 ? '$m×10^${parts[1].replaceFirst('+', '')}' : m;
  return t.replaceAll('-', '−');
}

class CalcScreen extends StatefulWidget {
  const CalcScreen({super.key});
  @override
  State<CalcScreen> createState() => _CalcScreenState();
}

class _CalcScreenState extends State<CalcScreen> {
  final List<String> tokens = [];
  final List<String> history = [];
  double ans = 0;
  bool degrees = true;
  bool done = false;
  String result = '';

  double evaluate() => Parser(tokens.join(), degrees, ans).parse();

  void press(String key) {
    HapticFeedback.selectionClick();
    setState(() {
      if (key == 'DEG' || key == 'RAD') {
        degrees = !degrees;
        done = false;
      } else if (key == 'C') {
        tokens.clear();
        done = false;
      } else if (key == '⌫') {
        if (tokens.isNotEmpty) tokens.removeLast();
        done = false;
      } else if (key == '=') {
        if (tokens.isEmpty || done) return;
        try {
          ans = evaluate();
          result = format(ans);
          history.insert(0, '${tokens.join()} = $result');
          done = true;
        } catch (_) {
          result = 'Erreur';
        }
        return;
      } else {
        if (done) {
          tokens.clear();
          const ops = ['+', '−', '×', '÷', 'xʸ', 'x²', '1/x', 'x!', '%'];
          if (ops.contains(key)) tokens.add('Ans');
          done = false;
        }
        const fn = ['sin', 'cos', 'tan', 'asin', 'acos', 'atan', 'ln', 'log', '√'];
        const map = {
          'xʸ': ['^'],
          'x²': ['^', '2'],
          '1/x': ['^', '−', '1'],
          'x!': ['!'],
        };
        if (fn.contains(key)) {
          tokens.add('$key(');
        } else {
          tokens.addAll(map[key] ?? [key]);
        }
      }
      // live preview
      try {
        result = tokens.isEmpty ? '' : format(evaluate());
      } catch (_) {
        result = '';
      }
    });
  }

  void showHistory() {
    showModalBottomSheet(
      context: context,
      backgroundColor: sciKey,
      showDragHandle: true,
      builder: (_) => history.isEmpty
          ? const Center(child: Text('Aucun calcul pour le moment'))
          : ListView(
              children: [
                for (final h in history)
                  ListTile(title: Text(h, textAlign: TextAlign.right)),
              ],
            ),
    );
  }

  Widget row(List<String> keys, {bool sci = false}) => Expanded(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final k in keys)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Material(
                    color: k == '='
                        ? accent
                        : sci
                            ? sciKey
                            : ['÷', '×', '−', '+', 'C', '⌫', '%'].contains(k)
                                ? opKey
                                : numKey,
                    borderRadius: BorderRadius.circular(sci ? 10 : 18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(sci ? 10 : 18),
                      onTap: () => press(k),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            k,
                            style: TextStyle(
                              fontSize: sci ? 17 : 27,
                              color: k == '=' ? bg : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final mode = degrees ? 'DEG' : 'RAD';
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        tooltip: 'Historique',
                        onPressed: showHistory,
                        icon: const Icon(Icons.history),
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        reverse: true,
                        child: SizedBox(
                          width: double.infinity,
                          child: Text(
                            tokens.isEmpty ? '0' : tokens.join(),
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: done ? 22 : 36,
                              color: done ? Colors.white60 : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        result,
                        style: TextStyle(
                          fontSize: done ? 46 : 26,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 3,
                child: Column(children: [
                  row([mode, '(', ')', 'Ans', 'x!'], sci: true),
                  row(['sin', 'cos', 'tan', 'π', 'e'], sci: true),
                  row(['asin', 'acos', 'atan', '1/x', 'x²'], sci: true),
                  row(['ln', 'log', '√', 'xʸ'], sci: true),
                ]),
              ),
              Expanded(
                flex: 5,
                child: Column(children: [
                  row(['C', '⌫', '%', '÷']),
                  row(['7', '8', '9', '×']),
                  row(['4', '5', '6', '−']),
                  row(['1', '2', '3', '+']),
                  row(['00', '0', '.', '=']),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
