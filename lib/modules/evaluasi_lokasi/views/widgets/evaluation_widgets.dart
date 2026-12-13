import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class EvaluationAsset extends StatelessWidget {
  const EvaluationAsset(this.name, {super.key});
  final String name;
  @override
  Widget build(BuildContext context) =>
      SvgPicture.asset('assets/evaluation/$name.svg');
}
