import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';

import '../../app_config.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../providers.dart';
import '../../shared/widgets/amount_text.dart';
import '../../shared/widgets/empty_state.dart';
import '../reminders/reminder_sheet.dart';

class TransactionDetailScreen extends ConsumerWidget {
  const TransactionDetailScreen({super.key, required this.transactionId});

  final String transactionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactionAsync = ref.watch(transactionProvider(transactionId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Entry'),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () =>
                context.push('/transaction/$transactionId/edit'),
          ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmDelete(context, ref),
          ),
        ],
      ),
      body: transactionAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => const Center(child: Text('Could not load entry')),
        data: (item) {
          if (item == null) {
            return const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Entry not found',
              message: 'This entry may have been deleted.',
            );
          }
          final transaction = item.transaction;
          final isReceivable = transaction.direction == 'receivable';
          final color = isReceivable
              ? MoneyColors.receivable(context)
              : MoneyColors.payable(context);
          final contact = ref
              .watch(contactProvider(transaction.contactId))
              .value
              ?.contact;
          final payments = ref.watch(paymentsProvider(transactionId));
          final attachments = ref.watch(attachmentsProvider(transactionId));
          final muted = Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              _EntryHeader(
                item: item,
                color: color,
                contactName: contact?.name ?? 'Contact',
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () => showReminderSheet(
                        context,
                        ref,
                        contactName: contact?.name ?? 'Contact',
                        phone: contact?.phoneE164,
                        amountMinor: item.outstandingMinor,
                        isReceivable: isReceivable,
                        transactionId: transaction.id,
                        dueDateLabel: transaction.dueDate == null
                            ? null
                            : formatDate(transaction.dueDate!),
                      ),
                      icon: const Icon(Icons.notifications_active_outlined),
                      label: const Text('Remind'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () => _addPayment(context, ref, item),
                      icon: const Icon(Icons.payments_outlined),
                      label: const Text('Payment'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () =>
                          _addAttachment(context, ref, transactionId),
                      icon: const Icon(Icons.attach_file),
                      label: const Text('Bill'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _SectionTitle('Payments'),
              payments.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: LinearProgressIndicator(),
                ),
                error: (error, _) => Text('Could not load payments', style: muted),
                data: (list) {
                  if (list.isEmpty) {
                    return Text('No payments recorded yet.', style: muted);
                  }
                  return Column(
                    children: list
                        .map(
                          (payment) => _PaymentTile(
                            payment: payment,
                            onDelete: () =>
                                _confirmDeletePayment(context, ref, payment),
                          ),
                        )
                        .toList(),
                  );
                },
              ),
              const SizedBox(height: 20),
              _SectionTitle('Bills & photos'),
              attachments.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: LinearProgressIndicator(),
                ),
                error: (error, _) =>
                    Text('Could not load attachments', style: muted),
                data: (list) {
                  if (list.isEmpty) {
                    return Text('No bills attached.', style: muted);
                  }
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: list
                        .map(
                          (attachment) => _AttachmentTile(
                            attachment: attachment,
                            onDelete: () =>
                                _deleteAttachment(context, ref, attachment),
                          ),
                        )
                        .toList(),
                  );
                },
              ),
              if (transaction.note != null &&
                  transaction.note!.isNotEmpty) ...[
                const SizedBox(height: 20),
                _SectionTitle('Note'),
                Text(transaction.note!),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete entry?'),
        content: const Text('This hides the entry and its payments.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(repositoryProvider).deleteTransaction(transactionId);
    await ref.read(notificationServiceProvider).cancel(transactionId);
    if (context.mounted) context.pop();
  }

  Future<void> _addPayment(
    BuildContext context,
    WidgetRef ref,
    TransactionWithOutstanding item,
  ) async {
    final controller = TextEditingController(
      text: item.outstandingMinor > 0
          ? formatPaiseForInput(item.outstandingMinor)
          : '',
    );
    final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add payment'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [CurrencyInputFormatter()],
            decoration: const InputDecoration(
              labelText: 'Amount paid',
              prefixText: '₹ ',
            ),
            validator: (value) {
              if (parseMoneyToPaise(value ?? '') <= 0) {
                return 'Enter an amount';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(repositoryProvider).addPayment(
            transactionId: item.transaction.id,
            amountMinor: parseMoneyToPaise(controller.text),
          );
    }
    controller.dispose();
  }

  Future<void> _confirmDeletePayment(
    BuildContext context,
    WidgetRef ref,
    Payment payment,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove payment?'),
        content: Text(formatMoney(payment.amountMinor)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(repositoryProvider).deletePayment(payment.id);
    }
  }

  Future<void> _addAttachment(
    BuildContext context,
    WidgetRef ref,
    String transactionId,
  ) async {
    final source = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take photo'),
              onTap: () => Navigator.of(sheetContext).pop('camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose photo'),
              onTap: () => Navigator.of(sheetContext).pop('gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: const Text('Choose file'),
              onTap: () => Navigator.of(sheetContext).pop('file'),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    String? path;
    try {
      if (source == 'camera' || source == 'gallery') {
        final picked = await ImagePicker().pickImage(
          source: source == 'camera' ? ImageSource.camera : ImageSource.gallery,
          imageQuality: 85,
        );
        path = picked?.path;
      } else {
        final result = await FilePicker.pickFile(
          type: FileType.custom,
          allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
        );
        path = result?.path;
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File picker is not available here')),
        );
      }
      return;
    }
    if (path == null) return;

    try {
      final service = ref.read(attachmentServiceProvider);
      final repository = ref.read(repositoryProvider);
      final saved = await service.save(path);
      final id = await repository.addAttachment(
        kind: saved.mime.startsWith('image/') ? 'image' : 'file',
        localPath: saved.path,
        transactionId: transactionId,
        mime: saved.mime,
        sizeBytes: saved.sizeBytes,
        sha256: saved.sha256,
      );
      final userId = ref.read(currentUserIdProvider);
      if (AppConfig.cloudEnabled && userId != null) {
        try {
          final remote = await service.upload(
            localPath: saved.path,
            attachmentId: id,
            userId: userId,
            mime: saved.mime,
          );
          await repository.setAttachmentRemotePath(id, remote);
        } catch (_) {
          // Kept locally; the file can be uploaded on a later attempt.
        }
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not attach file')),
        );
      }
    }
  }

  Future<void> _deleteAttachment(
    BuildContext context,
    WidgetRef ref,
    Attachment attachment,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove attachment?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(repositoryProvider).deleteAttachment(attachment.id);
    final localPath = attachment.localPath;
    if (localPath != null) {
      await ref.read(attachmentServiceProvider).deleteIfExists(localPath);
    }
  }
}

class _EntryHeader extends StatelessWidget {
  const _EntryHeader({
    required this.item,
    required this.color,
    required this.contactName,
  });

  final TransactionWithOutstanding item;
  final Color color;
  final String contactName;

  @override
  Widget build(BuildContext context) {
    final transaction = item.transaction;
    final isReceivable = transaction.direction == 'receivable';
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: color.withValues(alpha: 0.08),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.15),
                child: Icon(
                  isReceivable ? Icons.south_west : Icons.north_east,
                  color: color,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isReceivable ? 'You gave' : 'You got',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    Text(
                      contactName,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          AmountText(
            paise: transaction.amountMinor,
            color: color,
            style: Theme.of(context).textTheme.displaySmall,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Chip(
                label: item.isSettled
                    ? 'Paid'
                    : item.paidMinor > 0
                        ? 'Partial'
                        : 'Unpaid',
                color: item.isSettled
                    ? MoneyColors.receivable(context)
                    : color,
              ),
              if (transaction.dueDate != null)
                _Chip(
                  label: dueLabel(transaction.dueDate!),
                  color: scheme.onSurfaceVariant,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Entry date: ${formatDate(transaction.entryDate)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (item.paidMinor > 0)
            Text(
              'Paid ${formatMoney(item.paidMinor)} • '
              'Outstanding ${formatMoney(item.outstandingMinor)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: Theme.of(context)
            .textTheme
            .labelMedium
            ?.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _PaymentTile extends StatelessWidget {
  const _PaymentTile({required this.payment, required this.onDelete});

  final Payment payment;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          Icons.check_circle_outline,
          color: MoneyColors.receivable(context),
        ),
        title: Text(formatMoney(payment.amountMinor)),
        subtitle: Text(formatDateTime(payment.paidAt)),
        trailing: IconButton(
          tooltip: 'Remove',
          icon: const Icon(Icons.delete_outline),
          onPressed: onDelete,
        ),
      ),
    );
  }
}

class _AttachmentTile extends ConsumerStatefulWidget {
  const _AttachmentTile({required this.attachment, required this.onDelete});

  final Attachment attachment;
  final VoidCallback onDelete;

  @override
  ConsumerState<_AttachmentTile> createState() => _AttachmentTileState();
}

class _AttachmentTileState extends ConsumerState<_AttachmentTile> {
  String? _path;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  Future<void> _resolve() async {
    String? path;
    try {
      path = await ref
          .read(attachmentServiceProvider)
          .resolveLocal(widget.attachment);
    } catch (_) {
      path = null;
    }
    if (!mounted) return;
    setState(() {
      _path = path;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final attachment = widget.attachment;
    final isImage = attachment.mime?.startsWith('image/') ?? false;
    final scheme = Theme.of(context).colorScheme;
    final path = _path;
    return SizedBox(
      width: 112,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: path == null ? null : () => OpenFilex.open(path),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 112,
                height: 112,
                child: _loading
                    ? Container(
                        color: scheme.surfaceContainerHighest,
                        child: const Center(
                          child: SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      )
                    : path == null
                        ? Container(
                            color: scheme.surfaceContainerHighest,
                            child: Icon(
                              isImage
                                  ? Icons.image_not_supported_outlined
                                  : Icons.picture_as_pdf_outlined,
                            ),
                          )
                        : isImage
                            ? Image.file(
                                File(path),
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stack) =>
                                    Container(
                                  color: scheme.surfaceContainerHighest,
                                  child: const Icon(
                                    Icons.broken_image_outlined,
                                  ),
                                ),
                              )
                            : Container(
                                color: scheme.surfaceContainerHighest,
                                child:
                                    const Icon(Icons.picture_as_pdf_outlined),
                              ),
              ),
            ),
          ),
          Positioned(
            top: -10,
            right: -10,
            child: IconButton.filledTonal(
              iconSize: 16,
              visualDensity: VisualDensity.compact,
              tooltip: 'Remove',
              icon: const Icon(Icons.close),
              onPressed: widget.onDelete,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: Theme.of(context)
            .textTheme
            .titleMedium
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}
