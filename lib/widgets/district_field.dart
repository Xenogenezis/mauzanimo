import 'package:flutter/material.dart';
import 'package:stray_pets_mu/lang/app_strings.dart';
import 'package:stray_pets_mu/utils/districts.dart';

String districtLabel(String key, String lang) => AppStrings.get('district_$key', lang);

/// District picker for post forms. [value] null means "not chosen yet";
/// forms then fall back to the district named in the location text.
class DistrictField extends StatelessWidget {
  final String? value;
  final String lang;
  final ValueChanged<String?> onChanged;

  const DistrictField({super.key, required this.value, required this.lang, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String?>(
      key: const Key('district_field'),
      initialValue: isDistrict(value) ? value : null,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: AppStrings.get('district', lang),
        prefixIcon: const Icon(Icons.map_outlined),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      hint: Text(AppStrings.get('district_pick_hint', lang)),
      items: [
        for (final d in kDistricts) DropdownMenuItem<String?>(value: d, child: Text(districtLabel(d, lang))),
      ],
      onChanged: onChanged,
    );
  }
}
