// flutter/lib/widgets/terminal_view.dart
import 'package:flutter/material.dart';

class TerminalView extends StatefulWidget {
  const TerminalView({super.key});

  @override
  State<TerminalView> createState() => _TerminalViewState();
}

class _TerminalViewState extends State<TerminalView> {
  final _controller = TextEditingController();
  final _output = <String>[];

  void _executeCommand(String cmd) {
    setState(() => _output.add('> $cmd'));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            itemCount: _output.length,
            itemBuilder: (_, i) => Text(_output[i]),
          ),
        ),
        TextField(
          controller: _controller,
          onSubmitted: (v) {
            _executeCommand(v);
            _controller.clear();
          },
          decoration: const InputDecoration(hintText: 'xiyuan> '),
        ),
      ],
    );
  }
}
