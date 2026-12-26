import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/diagnostics/error_log.dart';
import '../../../core/ui/ui.dart';
import '../../../core/version.dart';
import '../domain/feedback_text.dart';

/// Settings → Send feedback: what happened, a screenshot if you want, the error log if you want. All of it is on this page before it
/// goes, and it goes through the phone's own share sheet: Spotter sends nothing by itself.
class FeedbackScreen extends ConsumerStatefulWidget {
  const FeedbackScreen({super.key, this.pickImage, this.share});

  /// Replaced in tests.
  final Future<XFile?> Function()? pickImage;
  final Future<void> Function(ShareParams params)? share;

  @override
  ConsumerState<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends ConsumerState<FeedbackScreen> {
  final _text = TextEditingController();
  String? _picture;
  bool _withLog = false, _busy = false;
  String _log = '';
  int _errors = 0;

  @override
  void initState() {
    super.initState();
    ErrorLog.instance.entries().then((e) async {
      final log = feedbackLog(e);
      if (!mounted) return;
      setState(() {
        _log = log;
        _errors = e.length;
      });
    });
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final x = await (widget.pickImage?.call() ?? ImagePicker().pickImage(source: ImageSource.gallery));
      if (x != null && mounted) setState(() => _picture = x.path);
    } catch (e, st) {
      ErrorLog.instance.recordCaught(e, st);
      if (mounted) _say('Spotter cannot open your photos. You can allow it in the phone\'s Settings.');
    }
  }

  void _say(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> _send() async {
    final box = context.findRenderObject() as RenderBox?;
    setState(() => _busy = true);
    try {
      final files = <XFile>[if (_picture != null) XFile(_picture!)];
      if (_withLog && _errors > 0) {
        final f = File(p.join((await getTemporaryDirectory()).path, 'spotter-errors.txt'));
        await f.writeAsString(_log);
        files.add(XFile(f.path));
      }
      final params = ShareParams(
        text: feedbackText(_text.text, version: appVersion, system: '${Platform.operatingSystem} ${Platform.operatingSystemVersion}'),
        subject: 'Spotter Beta feedback',
        files: files.isEmpty ? null : files,
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      );
      await (widget.share?.call(params) ?? SharePlus.instance.share(params));
    } catch (e, st) {
      ErrorLog.instance.recordCaught(e, st);
      if (mounted) _say('That did not work. Your words are still here, try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(title: const Text('Send feedback')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + MediaQuery.viewInsetsOf(context).bottom),
          child: ListenableBuilder(
            listenable: _text,
            builder: (_, _) => SButton(
              key: const ValueKey('feedback-send'),
              label: 'Choose where to send it',
              busy: _busy,
              onPressed: _text.text.trim().isEmpty && _picture == null ? null : _send,
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text('What went wrong, felt slow or made no sense? Good things count too.', style: AppType.body.copyWith(color: t.textSecondary)),
          const SizedBox(height: 14),
          TextField(
            key: const ValueKey('feedback-text'),
            controller: _text,
            minLines: 5,
            maxLines: 12,
            maxLength: 4000,
            buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'I was doing… and then…'),
          ),
          const SizedBox(height: 12),
          Rows(children: [
            PlainRow(
              key: const ValueKey('feedback-picture'),
              onTap: _pick,
              title: _picture == null ? 'Add a screenshot' : 'Change the screenshot',
              detail: _picture == null ? 'Often says more than words' : null,
              trailing: _picture == null
                  ? Icon(Icons.add_photo_alternate_outlined, color: t.textSecondary)
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(File(_picture!), width: 44, height: 64, fit: BoxFit.cover, errorBuilder: (_, _, _) => const Icon(Icons.image_outlined)),
                      ),
                      IconButton(tooltip: 'Remove the screenshot', icon: const Icon(Icons.close_rounded), onPressed: () => setState(() => _picture = null)),
                    ]),
            ),
            if (_errors > 0)
              SwitchListTile(
                key: const ValueKey('feedback-log'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Add the error log'),
                subtitle: Text('$_errors ${_errors == 1 ? 'thing' : 'things'} went wrong lately'),
                value: _withLog,
                onChanged: (v) => setState(() => _withLog = v),
              ),
          ]),
          SExpand(
            open: _withLog && _errors > 0,
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('This is what goes with it:', style: AppType.bodyS.copyWith(color: t.textSecondary)),
                const SizedBox(height: 8),
                Container(
                  key: const ValueKey('feedback-log-text'),
                  constraints: const BoxConstraints(maxHeight: 240),
                  width: double.infinity,
                  decoration: BoxDecoration(color: t.raised, borderRadius: BorderRadius.circular(12)),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: SelectableText(_log, style: AppType.caption.copyWith(color: t.textSecondary)),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          Text('Your workouts and health data are not in it. The version of the app and of your phone\'s system are.', style: AppType.bodyS.copyWith(color: t.textTertiary)),
        ],
      ),
    );
  }
}
