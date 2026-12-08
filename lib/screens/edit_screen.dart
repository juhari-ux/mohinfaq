import 'package:flutter/material.dart';

import '../models/infaq.dart';
import 'infaq_form_screen.dart';

/// Skrin ubah: pembungkus nipis untuk [InfaqFormScreen].
class EditScreen extends StatelessWidget {
  const EditScreen({super.key, required this.infaq});
  final Infaq infaq;

  @override
  Widget build(BuildContext context) => InfaqFormScreen(initial: infaq);
}
