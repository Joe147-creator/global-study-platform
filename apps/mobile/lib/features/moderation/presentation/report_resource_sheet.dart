import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../application/resource_report_providers.dart';
import '../domain/resource_report.dart';

class ReportResourceButton extends ConsumerWidget {
  const ReportResourceButton({super.key, required this.resourceId});

  final String resourceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    return OutlinedButton.icon(
      onPressed: () async {
        final result =
            await showModalBottomSheet<ResourceReportSubmissionResult>(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              builder: (_) => _ReportResourceSheet(resourceId: resourceId),
            );
        if (!context.mounted || result == null) return;
        final message = switch (result) {
          ResourceReportSubmissionResult.submitted => strings.reportSubmitted,
          ResourceReportSubmissionResult.queuedOffline =>
            strings.reportQueuedOffline,
          ResourceReportSubmissionResult.previewOnly =>
            strings.previewReportNotSent,
          ResourceReportSubmissionResult.signInRequired =>
            strings.reportSignInRequired,
        };
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      },
      icon: const Icon(Icons.flag_outlined),
      label: Text(strings.reportResource),
    );
  }
}

class _ReportResourceSheet extends ConsumerStatefulWidget {
  const _ReportResourceSheet({required this.resourceId});

  final String resourceId;

  @override
  ConsumerState<_ReportResourceSheet> createState() =>
      _ReportResourceSheetState();
}

class _ReportResourceSheetState extends ConsumerState<_ReportResourceSheet> {
  final _formKey = GlobalKey<FormState>();
  final _detailsController = TextEditingController();
  ResourceReportReason? _reason;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) return;
    final reason = _reason;
    if (reason == null) return;
    setState(() => _isSubmitting = true);
    try {
      final repository = await ref.read(
        resourceReportRepositoryProvider.future,
      );
      final result = await repository.submitReport(
        resourceId: widget.resourceId,
        reason: reason,
        details: _detailsController.text,
      );
      if (mounted) Navigator.of(context).pop(result);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, bottomInset + 20),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                strings.reportResource,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(strings.reportResourceDescription),
              const SizedBox(height: 16),
              DropdownButtonFormField<ResourceReportReason>(
                initialValue: _reason,
                isExpanded: true,
                decoration: InputDecoration(labelText: strings.reportReason),
                items: ResourceReportReason.values
                    .map(
                      (reason) => DropdownMenuItem(
                        value: reason,
                        child: Text(
                          _reasonLabel(strings, reason),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(growable: false),
                validator: (value) =>
                    value == null ? strings.reportReasonRequired : null,
                onChanged: _isSubmitting
                    ? null
                    : (value) => setState(() => _reason = value),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _detailsController,
                enabled: !_isSubmitting,
                maxLength: 2000,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: strings.reportDetails,
                  hintText: strings.reportDetailsHint,
                  alignLabelWithHint: true,
                ),
                validator: (value) => (value?.length ?? 0) > 2000
                    ? strings.reportDetailsTooLong
                    : null,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(strings.submitReport),
              ),
              TextButton(
                onPressed: _isSubmitting
                    ? null
                    : () => Navigator.of(context).pop(),
                child: Text(strings.cancel),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _reasonLabel(AppStrings strings, ResourceReportReason reason) =>
      switch (reason) {
        ResourceReportReason.inaccurateInformation =>
          strings.reportReasonInaccurate,
        ResourceReportReason.copyrightConcern => strings.reportReasonCopyright,
        ResourceReportReason.inappropriateContent =>
          strings.reportReasonInappropriate,
        ResourceReportReason.privacyConcern => strings.reportReasonPrivacy,
        ResourceReportReason.other => strings.reportReasonOther,
      };
}
