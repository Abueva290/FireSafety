import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../../core/data/cloudinary_service.dart';
import '../../../core/data/inventory_repository.dart';
import '../../../core/data/product_repository.dart';
import '../../../core/data/service_job_repository.dart';
import '../../../core/models/job_completion.dart';
import '../../../core/models/service_job.dart';
import '../../../core/models/stock_unit.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/signature_pad.dart';
import '../../auth/auth_service.dart';

/// Complete job (Step 22): before/after photos, checklist, serviced units
/// with their next refill date, notes, and the customer's signature.
class CompleteJobScreen extends StatefulWidget {
  const CompleteJobScreen({super.key, required this.jobId});

  final String jobId;

  @override
  State<CompleteJobScreen> createState() => _CompleteJobScreenState();
}

class _CompleteJobScreenState extends State<CompleteJobScreen> {
  final _ticked = <String>{};
  final _serials = <String>{};
  final _signature = <List<Offset>>[];
  final _notes = TextEditingController();
  final _signedBy = TextEditingController();
  DateTime? _nextDue;
  String? _beforeUrl;
  String? _afterUrl;
  bool _uploadingBefore = false;
  bool _uploadingAfter = false;
  bool _started = false; // set up the defaults once

  @override
  void dispose() {
    _notes.dispose();
    _signedBy.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- photos

  Future<void> _pickPhoto({required bool before}) async {
    final messenger = ScaffoldMessenger.of(context);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(sheet, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(sheet, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    final file = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1280, // smaller file = faster upload
      imageQuality: 80,
    );
    if (file == null) return;

    _setUploading(before, true);
    try {
      final url = await CloudinaryService.upload(file);
      if (!mounted) return;
      setState(() {
        if (before) {
          _beforeUrl = url;
        } else {
          _afterUrl = url;
        }
      });
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Photo upload failed. $e')),
      );
    } finally {
      if (mounted) _setUploading(before, false);
    }
  }

  void _setUploading(bool before, bool value) {
    setState(() {
      if (before) {
        _uploadingBefore = value;
      } else {
        _uploadingAfter = value;
      }
    });
  }

  // ---------------------------------------------------------------- save

  Future<void> _complete(ServiceJob job, List<String> checklist) async {
    final missing = <String>[
      if (_ticked.length < checklist.length) 'tick every checklist item',
      if (_signature.isEmpty) 'get the customer\'s signature',
      if (_signedBy.text.trim().isEmpty) 'type the name of who signed',
      if (_uploadingBefore || _uploadingAfter) 'wait for the photos to upload',
    ];
    if (missing.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Please ${missing.join(', ')}.')),
      );
      return;
    }

    final jobs = context.read<ServiceJobRepository>();
    final inventory = context.read<InventoryRepository>();
    final staffName = context.read<AuthService>().currentUser?.name ?? 'Staff';
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Complete ${job.id}?'),
        content: Text(
          _serials.isEmpty
              ? 'The report will be saved and the customer will be told '
                  'the job is done.'
              : 'The report will be saved, and the next service date of '
                  '${_serials.length} unit(s) will be set to '
                  '${formatDate(_nextDue!)}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Complete job'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    jobs.completeWithReport(
      job.id,
      JobCompletion(
        completedBy: staffName,
        completedAt: DateTime.now(),
        checklist: checklist.where(_ticked.contains).toList(),
        servicedSerials: _serials.toList()..sort(),
        nextServiceDue: _serials.isEmpty ? null : _nextDue,
        notes: _notes.text.trim(),
        beforePhotoUrl: _beforeUrl,
        afterPhotoUrl: _afterUrl,
        signedBy: _signedBy.text.trim(),
        signature: _signature.map((s) => List<Offset>.from(s)).toList(),
      ),
    );
    for (final serial in _serials) {
      inventory.recordService(serial, nextDue: _nextDue);
    }
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text('${job.id} completed.')));
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final job = context.watch<ServiceJobRepository>().findById(widget.jobId);
    if (job == null) {
      return const Scaffold(body: Center(child: Text('Job not found.')));
    }
    final checklist = JobCompletion.checklistFor(job.type.name);
    final products = context.watch<ProductRepository>();
    final units = context
        .watch<InventoryRepository>()
        .ownedBy(job.customerId)
        .toList()
      ..sort((a, b) => a.serial.compareTo(b.serial));

    if (!_started) {
      _started = true;
      _signedBy.text = job.contactName;
      _nextDue = addMonths(DateTime.now(), 12); // extinguishers: yearly
    }

    return Scaffold(
      backgroundColor: AppColors.ground,
      appBar: AppBar(
        backgroundColor: AppColors.ground,
        surfaceTintColor: Colors.transparent,
        title: Text('Complete ${job.id}',
            style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          _section(
            '1. Photos',
            CloudinaryService.isReady
                ? 'Take a photo before and after the work.'
                : 'Photos are off: put your Cloudinary cloud name and '
                    'upload preset in cloudinary_service.dart.',
            Row(
              children: [
                Expanded(
                  child: _PhotoTile(
                    label: 'Before',
                    url: _beforeUrl,
                    uploading: _uploadingBefore,
                    onTap: CloudinaryService.isReady
                        ? () => _pickPhoto(before: true)
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _PhotoTile(
                    label: 'After',
                    url: _afterUrl,
                    uploading: _uploadingAfter,
                    onTap: CloudinaryService.isReady
                        ? () => _pickPhoto(before: false)
                        : null,
                  ),
                ),
              ],
            ),
          ),
          _section(
            '2. Checklist',
            '${job.type.label}: ${_ticked.length} of ${checklist.length} done',
            Column(
              children: [
                for (final item in checklist)
                  CheckboxListTile(
                    value: _ticked.contains(item),
                    onChanged: (v) => setState(() {
                      if (v == true) {
                        _ticked.add(item);
                      } else {
                        _ticked.remove(item);
                      }
                    }),
                    title: Text(item, style: const TextStyle(fontSize: 14)),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    activeColor: AppColors.red,
                  ),
              ],
            ),
          ),
          _section(
            '3. Units serviced',
            units.isEmpty
                ? 'This customer has no units in FireSafe yet.'
                : 'Tick the units you worked on. Their next service date '
                    'will be updated.',
            units.isEmpty
                ? const SizedBox.shrink()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final u in units)
                        CheckboxListTile(
                          value: _serials.contains(u.serial),
                          onChanged: (v) => setState(() {
                            if (v == true) {
                              _serials.add(u.serial);
                            } else {
                              _serials.remove(u.serial);
                            }
                          }),
                          title: Text(
                            u.serial,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(_unitSubtitle(
                              u, products.findById(u.productId)?.name)),
                          controlAffinity: ListTileControlAffinity.leading,
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          activeColor: AppColors.red,
                        ),
                      if (_serials.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                          ),
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _nextDue!,
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now()
                                  .add(const Duration(days: 365 * 3)),
                            );
                            if (picked != null) {
                              setState(() => _nextDue = picked);
                            }
                          },
                          icon: const Icon(Icons.event, size: 18),
                          label: Text(
                              'Next service: ${formatDate(_nextDue!)}'),
                        ),
                      ],
                    ],
                  ),
          ),
          _section(
            '4. Notes (optional)',
            null,
            TextField(
              controller: _notes,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'e.g. Replaced the hose of EXT-P1-0003',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          _section(
            '5. Customer signature',
            'Ask the customer to sign to confirm the work is done.',
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SignaturePad(
                  strokes: _signature,
                  onChanged: () => setState(() {}),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _signedBy,
                        decoration: const InputDecoration(
                          labelText: 'Signed by',
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _signature.isEmpty
                          ? null
                          : () => setState(_signature.clear),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.line)),
          ),
          child: FilledButton(
            onPressed: () => _complete(job, checklist),
            child: const Text('Complete job'),
          ),
        ),
      ),
    );
  }

  String _unitSubtitle(StockUnit u, String? name) {
    final due = u.nextServiceDue;
    return '${name ?? 'Unit'}'
        '${due == null ? '' : ' · due ${formatDate(due)}'}';
  }

  Widget _section(String title, String? hint, Widget child) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title,
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          if (hint != null) ...[
            const SizedBox(height: 4),
            Text(hint,
                style: const TextStyle(fontSize: 13, color: AppColors.muted)),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    required this.label,
    required this.url,
    required this.uploading,
    required this.onTap,
  });

  final String label;
  final String? url;
  final bool uploading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Widget inside;
    if (uploading) {
      inside = const Center(child: CircularProgressIndicator());
    } else if (url != null) {
      inside = Image.network(url!, fit: BoxFit.cover);
    } else {
      inside = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add_a_photo_outlined,
              color: onTap == null ? AppColors.line : AppColors.muted),
          const SizedBox(height: 6),
          Text(label,
              style: TextStyle(
                  color: onTap == null ? AppColors.line : AppColors.muted)),
        ],
      );
    }
    return AspectRatio(
      aspectRatio: 1,
      child: Material(
        color: AppColors.ground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: uploading ? null : onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              inside,
              if (url != null && !uploading)
                Positioned(
                  left: 8,
                  bottom: 8,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(label,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 12)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
