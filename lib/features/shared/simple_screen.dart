// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class SimpleScreen extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const SimpleScreen(this.title, this.children, {super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: ListView(padding: const EdgeInsets.all(20), children: children),
  );
}
