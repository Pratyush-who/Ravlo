import 'dart:ui' as ui;

import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/core/sync/sync_operation.dart';
import 'package:daily_mind/core/sync/sync_queue_service.dart';
import 'package:daily_mind/features/sharing/presentation/score_card_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

Future<void> showShareScoreSheet(
  BuildContext context,
  WidgetRef ref,
  ShareScoreCardData data,
) async {
  // Track share initiation separately from confirmed publication.
  await ref.read(syncQueueServiceProvider).enqueue(
    type: SyncOperationType.analyticsEvent,
    idempotencyKey: 'share-init-${const Uuid().v4()}',
    payload: {
      'event_name': 'share_initiated',
      'properties': {
        'challenge_date': data.challengeDate,
        'challenge_number': data.challengeNumber,
        'total_score': data.totalScore,
      },
    },
  );

  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: DmColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      side: BorderSide(color: DmColors.border),
    ),
    builder: (_) => _ShareScoreSheet(data: data),
  );
}

class _ShareScoreSheet extends ConsumerStatefulWidget {
  const _ShareScoreSheet({required this.data});

  final ShareScoreCardData data;

  @override
  ConsumerState<_ShareScoreSheet> createState() => _ShareScoreSheetState();
}

class _ShareScoreSheetState extends ConsumerState<_ShareScoreSheet> {
  final _cardKey = GlobalKey();
  bool _busy = false;

  Future<void> _trackChannel(String channel) async {
    await ref.read(syncQueueServiceProvider).enqueue(
      type: SyncOperationType.analyticsEvent,
      idempotencyKey: 'share-ch-$channel-${const Uuid().v4()}',
      payload: {
        'event_name': 'share_channel_selected',
        'properties': {
          'channel': channel,
          'challenge_date': widget.data.challengeDate,
          'challenge_number': widget.data.challengeNumber,
        },
      },
    );
  }

  Future<Uint8List?> _capturePngBytes() async {
    final boundary =
        _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  }

  Future<void> _shareImage(String channel) async {
    setState(() => _busy = true);
    try {
      await _trackChannel(channel);
      final bytes = await _capturePngBytes();
      if (bytes == null) return;

      final file = XFile.fromData(
        bytes,
        mimeType: 'image/png',
        name: 'daily-mind-${widget.data.challengeDate}.png',
      );
      await SharePlus.instance.share(
        ShareParams(
          files: [file],
          text: widget.data.buildShareText(),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Share unavailable: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copyText() async {
    await _trackChannel('copy_text');
    await Clipboard.setData(ClipboardData(text: widget.data.buildShareText()));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Score text copied to clipboard.')),
      );
    }
  }

  Future<void> _shareOnX() async {
    await _trackChannel('x_intent');
    final text = Uri.encodeComponent(
      'Daily Mind #${widget.data.challengeNumber}: ${widget.data.totalScore}/100! Can you beat my score?',
    );
    final url = Uri.encodeComponent(widget.data.publicUrl);
    final intentUri = Uri.parse(
      'https://twitter.com/intent/tweet?text=$text&url=$url',
    );
    await launchUrl(intentUri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(DmSpacing.xl),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Share Score Card', style: theme.textTheme.titleLarge),
              const SizedBox(height: DmSpacing.lg),
              RepaintBoundary(
                key: _cardKey,
                child: BrandedScoreCard(data: widget.data),
              ),
              const SizedBox(height: DmSpacing.lg),
              DmButton(
                label: 'Share / Save PNG',
                icon: Icons.ios_share_rounded,
                loading: _busy,
                expand: true,
                onPressed: () => _shareImage('native_sheet'),
              ),
              const SizedBox(height: DmSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: DmButton(
                      label: 'Copy Text',
                      variant: DmButtonVariant.secondary,
                      icon: Icons.copy_rounded,
                      onPressed: _copyText,
                    ),
                  ),
                  const SizedBox(width: DmSpacing.sm),
                  Expanded(
                    child: DmButton(
                      label: 'Post on X',
                      variant: DmButtonVariant.secondary,
                      icon: Icons.open_in_new_rounded,
                      onPressed: _shareOnX,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: DmSpacing.sm),
              Text(
                'X intent opens with score text and link; attach the saved PNG manually if desired.',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
