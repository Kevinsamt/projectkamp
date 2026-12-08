import 'package:material_ui/material_ui.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/company_detail_page.dart';
import 'package:sambung_app/screens/job_detail_page.dart';
import 'package:sambung_app/screens/training_tab.dart';
import 'package:sambung_app/state/portal_store.dart';

void openJobDetailPage({
  required BuildContext context,
  required JobItem job,
  required Set<String> savedJobIds,
  required Set<String> appliedJobIds,
  required ValueChanged<String> onToggleSave,
  required ValueChanged<JobItem> onApplyJob,
}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => JobDetailPage(
        job: job,
        savedJobIds: savedJobIds,
        appliedJobIds: appliedJobIds,
        onToggleSave: onToggleSave,
        onApplyJob: onApplyJob,
      ),
    ),
  );
}

void openCompanyDetailPage({
  required BuildContext context,
  required String companyId,
  required List<JobItem> allJobs,
  required Set<String> savedJobIds,
  required Set<String> appliedJobIds,
  required ValueChanged<String> onToggleSave,
  required ValueChanged<JobItem> onApplyJob,
}) {
  final company = PortalScope.read(context).companyById(companyId);
  if (company == null) return;
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => CompanyDetailPage(
        company: company,
        allJobs: allJobs,
        savedJobIds: savedJobIds,
        appliedJobIds: appliedJobIds,
        onToggleSave: onToggleSave,
        onApplyJob: onApplyJob,
      ),
    ),
  );
}

void openCompaniesListPage({
  required BuildContext context,
  required List<JobItem> jobs,
  required Set<String> savedJobIds,
  required Set<String> appliedJobIds,
  required ValueChanged<String> onToggleSave,
  required ValueChanged<JobItem> onApplyJob,
}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => CompaniesListPage(
        jobs: jobs,
        savedJobIds: savedJobIds,
        appliedJobIds: appliedJobIds,
        onToggleSave: onToggleSave,
        onApplyJob: onApplyJob,
      ),
    ),
  );
}

void openTrainingDetailPage({
  required BuildContext context,
  required TrainingItem training,
}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => TrainingDetailPage(training: training),
    ),
  );
}
