import 'package:flutter/material.dart';

Future<double?> showAnxietyCheckinSheet(BuildContext context) {
  return showModalBottomSheet<double>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _AnxietyCheckinContent(),
  );
}

class _AnxietyCheckinContent extends StatefulWidget {
  const _AnxietyCheckinContent();

  @override
  State<_AnxietyCheckinContent> createState() => _AnxietyCheckinContentState();
}

class _AnxietyCheckinContentState extends State<_AnxietyCheckinContent> {
  double _value = 2.5;

  String _label(double v) {
    if (v <= 1.0) return '非常平静';
    if (v <= 2.0) return '轻微紧张';
    if (v <= 3.0) return '中度焦虑';
    if (v <= 4.0) return '较高焦虑';
    return '高度焦虑';
  }

  Color _color(double v) {
    if (v <= 2.5) return Colors.green;
    if (v <= 3.5) return Colors.orange;
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    final color = _color(_value);
    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('评估当前焦虑程度',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 20),
          Row(
            children: [
              const Text('平静', style: TextStyle(fontSize: 12)),
              Expanded(
                child: Slider(
                  value: _value,
                  min: 0,
                  max: 5,
                  divisions: 10,
                  activeColor: color,
                  onChanged: (v) => setState(() => _value = v),
                ),
              ),
              const Text('高度焦虑', style: TextStyle(fontSize: 12)),
            ],
          ),
          Text(
            '${_value.toStringAsFixed(1)}  ·  ${_label(_value)}',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.pop(context, _value),
              child: const Text('确认'),
            ),
          ),
        ],
      ),
    );
  }
}
