import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/gallery.dart';
import '../i18n/i18n.dart';
import 'sync_code.dart';
import 'sync_service.dart';

/// The code in a pasted sync link (…/mine#sync=CODE), or what was typed.
String codeFrom(String typed) {
  final at = typed.indexOf('sync=');
  return (at < 0 ? typed : typed.substring(at + 5)).trim();
}

/// Sync between devices: turning it on, joining with a code and turning it
/// off.
class SyncScreen extends StatefulWidget {
  const SyncScreen({super.key, required this.sync});

  final Sync sync;

  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends State<SyncScreen> {
  final _typed = TextEditingController();
  var _busy = false;
  String? _error;

  Sync get sync => widget.sync;

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  Future<void> _turnOn([String? typed]) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await sync.turnOn(typed);
      _typed.clear();
    } on SyncException catch (e) {
      _error = e.message;
    } on SyncCodeException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _offEverywhere() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(t('Turn off sync everywhere?')),
        content: Text(
          t(
            'The locked copy on the server is deleted, and your other devices stop syncing. Everything already on each device stays there.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(t('Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(t('Turn off')),
          ),
        ],
      ),
    );
    if (sure != true) return;
    try {
      await sync.turnOffEverywhere();
    } on SyncException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _copy(String text, String what) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(what)));
  }

  String _status(BuildContext context) {
    switch (sync.state) {
      case SyncState.syncing:
        return t('Syncing…');
      case SyncState.offline:
      case SyncState.failed:
        return sync.message;
      case SyncState.done:
      case SyncState.off:
        if (sync.last == 0) return t('Not synced yet');
        final at = DateTime.fromMillisecondsSinceEpoch(sync.last);
        final time = TimeOfDay.fromDateTime(at).format(context);
        final today = DateUtils.isSameDay(at, DateTime.now());
        return today
            ? '${t('Synced at')} $time'
            : '${t('Synced on')} ${at.day}/${at.month}, $time';
    }
  }

  @override
  Widget build(BuildContext context) => GalleryScaffold(
    title: t('Sync between devices'),
    plain: true,
    body: ListenableBuilder(
      listenable: sync,
      builder: (context, _) {
        final theme = Theme.of(context);
        final error = _error;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Text(
              t(
                'Keep your notes, highlights, lists, plans, sermon notes and prayers the same on this phone, other phones and the website. There is no account. Everything is locked on the device with your sync code before it is sent, so nobody else can read it, not even the server that keeps it.',
              ),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            if (sync.on) ...[
              Text(t('Your sync code'), style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              SelectableText(
                sync.code,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontFamily: 'monospace',
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                t(
                  'Type it on your other devices, or open the link there. Keep it to yourself: anyone with it can see and change your notes.',
                ),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.copy),
                    label: Text(t('Copy code')),
                    onPressed: () => _copy(sync.code, t('Code copied')),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.link),
                    label: Text(t('Copy link')),
                    onPressed: () =>
                        _copy(sync.link(sync.code), t('Link copied')),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              GalleryRow(
                leading: Icon(switch (sync.state) {
                  SyncState.offline => Icons.cloud_off_outlined,
                  SyncState.failed => Icons.error_outline,
                  _ => Icons.cloud_done_outlined,
                }),
                title: _status(context),
                under: sync.joined > 0
                    ? '${sync.joined} ${t('notes changed on two devices: both versions were kept')}'
                    : null,
                trailing: sync.state == SyncState.syncing
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : null,
                onTap: sync.syncNow,
              ),
              GalleryRow(
                leading: const Icon(Icons.sync),
                title: t('Sync now'),
                onTap: sync.syncNow,
              ),
              GalleryRow(
                leading: const Icon(Icons.phonelink_erase_outlined),
                title: t('Stop syncing on this phone'),
                under: t('Your other devices carry on'),
                onTap: sync.turnOffHere,
              ),
              GalleryRow(
                leading: const Icon(Icons.delete_outline),
                title: t('Turn off everywhere'),
                under: t('Deletes the locked copy on the server'),
                onTap: _offEverywhere,
              ),
            ] else ...[
              if (sync.message.isNotEmpty) ...[
                Text(sync.message, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 12),
              ],
              FilledButton.icon(
                icon: const Icon(Icons.sync),
                label: Text(t('Turn on sync')),
                onPressed: _busy ? null : _turnOn,
              ),
              const SizedBox(height: 4),
              Text(
                t('Makes a new sync code on this phone.'),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 28),
              Text(
                t('Already syncing on another device?'),
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _typed,
                enabled: !_busy,
                autocorrect: false,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: t('Sync code or link'),
                  hintText: 'XXXXX-XXXXX-XXXXX-XXXXX-XXXXX',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (text) => _turnOn(codeFrom(text)),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _busy ? null : () => _turnOn(codeFrom(_typed.text)),
                child: Text(t('Join')),
              ),
              const SizedBox(height: 4),
              Text(
                t(
                  'What is on this phone and what is already synced are joined: nothing on either side is lost.',
                ),
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(
                error,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            if (_busy) ...[
              const SizedBox(height: 16),
              const Center(child: CircularProgressIndicator()),
            ],
          ],
        );
      },
    ),
  );
}
