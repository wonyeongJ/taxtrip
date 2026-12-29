import 'package:flutter/material.dart';

class AirplaneLoading extends StatefulWidget {
  const AirplaneLoading({super.key});

  @override
  State<AirplaneLoading> createState() => _AirplaneLoadingState();
}

class _AirplaneLoadingState extends State<AirplaneLoading>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 60,
      height: 60,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return Transform.rotate(
            angle: _controller.value * 6.28,
            child: const Text('✈️', style: TextStyle(fontSize: 50)),
          );
        },
      ),
    );
  }
}
