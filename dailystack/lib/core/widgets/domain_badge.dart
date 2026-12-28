import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'ui.dart';

class DomainBadge extends StatelessWidget {
  final String domainCode;

  const DomainBadge({super.key, required this.domainCode});

  static bool isBackend(String code) => code.toUpperCase() == 'BACKEND';

  static Color colorFor(String code) => AppColors.backend;

  static IconData iconFor(String code) => Icons.dns_rounded;

  @override
  Widget build(BuildContext context) {
    final code = domainCode.toUpperCase();
    final Color badgeColor = switch (code) {
      'JAVA' => AppColors.javaAccent,
      _ => context.tokens.brandBright,
    };
    return TagPill(
      label: 'Java & Spring Boot',
      color: badgeColor,
      icon: iconFor(domainCode),
    );
  }
}
