import 'package:dailygram/app/providers/app_providers.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_management_controller.dart';
import 'package:dailygram/features/anniversaries/application/anniversary_projection_service.dart';
import 'package:dailygram/features/anniversaries/domain/anniversary.dart';
import 'package:dailygram/features/anniversaries/presentation/widgets/anniversary_card.dart';
import 'package:dailygram/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class AnniversariesPage extends ConsumerStatefulWidget {
  const AnniversariesPage({super.key});

  @override
  ConsumerState<AnniversariesPage> createState() => _AnniversariesPageState();
}

class _AnniversariesPageState extends ConsumerState<AnniversariesPage> {
  bool _writing = false;
  String? _message;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    ref.watch(anniversaryManagementControllerProvider);
    final values = ref.watch(anniversaryListProjectionProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.anniversaryTitle),
        actions: [
          IconButton(
            tooltip: l10n.anniversaryCreateTitle,
            onPressed: () => context.push('/anniversaries/new'),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: values.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _SafeState(
          message: l10n.anniversaryReadFailed,
          actionLabel: l10n.retryAction,
          onAction: () => ref.invalidate(anniversaryListProjectionProvider),
        ),
        data: (items) => _buildItems(items, l10n),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: l10n.anniversaryCreateTitle,
        onPressed: () => context.push('/anniversaries/new'),
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildItems(
    List<AnniversaryProjection> values,
    AppLocalizations l10n,
  ) {
    if (values.isEmpty) {
      return _SafeState(
        message: l10n.anniversaryEmpty,
        actionLabel: l10n.anniversaryCreateTitle,
        onAction: () => context.push('/anniversaries/new'),
      );
    }
    final active = values
        .where((value) => value.anniversary.status == AnniversaryStatus.active)
        .toList();
    final archived = values
        .where(
          (value) => value.anniversary.status == AnniversaryStatus.archived,
        )
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        if (_message != null)
          Semantics(
            liveRegion: true,
            child: MaterialBanner(
              content: Text(_message!),
              actions: [
                TextButton(
                  onPressed: () => setState(() => _message = null),
                  child: Text(l10n.confirmAction),
                ),
              ],
            ),
          ),
        if (active.isNotEmpty) ...[
          _SectionTitle(l10n.anniversaryActiveSection),
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: active.length,
            onReorderItem: (oldIndex, newIndex) =>
                _reorder(active, oldIndex, newIndex),
            itemBuilder: (context, index) {
              final value = active[index];
              return AnniversaryCard(
                key: ValueKey(value.anniversary.id),
                value: value,
                onTap: () =>
                    context.push('/anniversaries/${value.anniversary.id}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: l10n.anniversaryArchiveAction,
                      constraints: const BoxConstraints.tightFor(
                        width: 48,
                        height: 48,
                      ),
                      onPressed: _writing
                          ? null
                          : () => _archive(value.anniversary.id),
                      icon: const Icon(Icons.archive_outlined),
                    ),
                    ReorderableDragStartListener(
                      index: index,
                      child: const Padding(
                        padding: EdgeInsets.all(12),
                        child: Icon(Icons.drag_handle),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
        if (archived.isNotEmpty) ...[
          _SectionTitle(l10n.anniversaryArchivedSection),
          for (final value in archived)
            AnniversaryCard(
              value: value,
              onTap: () =>
                  context.push('/anniversaries/${value.anniversary.id}'),
              trailing: PopupMenuButton<_ArchivedAction>(
                onSelected: (action) => switch (action) {
                  _ArchivedAction.restore => _restore(value.anniversary.id),
                  _ArchivedAction.delete => _delete(value.anniversary.id),
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: _ArchivedAction.restore,
                    child: Text(l10n.anniversaryRestoreAction),
                  ),
                  PopupMenuItem(
                    value: _ArchivedAction.delete,
                    child: Text(l10n.anniversaryDeleteAction),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Future<void> _reorder(
    List<AnniversaryProjection> values,
    int oldIndex,
    int newIndex,
  ) async {
    if (_writing || oldIndex == newIndex) return;
    final ids = values.map((value) => value.anniversary.id).toList();
    final moved = ids.removeAt(oldIndex);
    ids.insert(newIndex, moved);
    await _run(
      () => ref
          .read(anniversaryManagementControllerProvider)
          .reorder(status: AnniversaryStatus.active, orderedIds: ids),
    );
  }

  Future<void> _archive(String id) =>
      _run(() => ref.read(anniversaryManagementControllerProvider).archive(id));

  Future<void> _restore(String id) =>
      _run(() => ref.read(anniversaryManagementControllerProvider).restore(id));

  Future<void> _delete(String id) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.anniversaryDeleteAction),
        content: Text(l10n.anniversaryDeleteConfirmation),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancelAction),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.confirmAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(
      () => ref.read(anniversaryManagementControllerProvider).delete(id),
    );
  }

  Future<void> _run(
    Future<AnniversaryManagementWriteResult> Function() action,
  ) async {
    setState(() {
      _writing = true;
      _message = null;
    });
    final result = await action();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _writing = false;
      _message = switch (result) {
        AnniversaryManagementWriteResult.success => null,
        AnniversaryManagementWriteResult.failure =>
          l10n.anniversaryOperationFailed,
        AnniversaryManagementWriteResult.busy => l10n.anniversaryOperationBusy,
      };
    });
  }
}

enum _ArchivedAction { restore, delete }

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.value);

  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
    child: Text(value, style: Theme.of(context).textTheme.titleMedium),
  );
}

class _SafeState extends StatelessWidget {
  const _SafeState({
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    ),
  );
}
