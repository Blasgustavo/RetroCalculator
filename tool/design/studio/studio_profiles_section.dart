import 'package:flutter/material.dart';
import 'studio_controller.dart';

class StudioProfilesSection extends StatelessWidget {
  const StudioProfilesSection({super.key, required this.controller});

  final StudioController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text(
          'Calculadoras',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        for (final profile in controller.document.profiles)
          ListTile(
            dense: true,
            title: Text(profile.id),
            selected: controller.selectedProfileId == profile.id,
            onTap: () => controller.selectProfile(profile.id),
          ),
        ElevatedButton(
          key: const Key('studio.profiles.add'),
          onPressed: () => controller.addProfile('nueva'),
          child: const Text('Nueva calculadora'),
        ),
      ],
    );
  }
}
