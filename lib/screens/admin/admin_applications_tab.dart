import 'package:flutter/material.dart';
import 'package:sambung_app/screens/admin/applicants_page.dart';

/// Compatibility entry for the former admin applications tab.
/// The application review UI is now provided by [ApplicantsPage].
class AdminApplicationsTab extends StatelessWidget {
  const AdminApplicationsTab({super.key});

  @override
  Widget build(BuildContext context) => const ApplicantsPage();
}
