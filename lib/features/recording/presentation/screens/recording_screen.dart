import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/audio/sound_manager.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/providers/audio_providers.dart';
import '../../../home/providers/home_provider.dart';
import '../../providers/recording_phase_provider.dart';
import '../../providers/recording_provider.dart';
import '../widgets/waveform_visualizer.dart';
import '../widgets/arc_progress.dart';
import '../widgets/breathing_dot.dart';
import '../widgets/mini_insight_card.dart';
import '../widgets/self_assessment_chips.dart';
import '../widgets/quiet_word_text.dart';

class RecordingScreen extends ConsumerStatefulWidget {
  final int durationSeconds;

  const RecordingScreen({super.key, this.durationSeconds = 30});

  @override
  ConsumerState<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends ConsumerState<RecordingScreen> {
  late final RecordingPhaseNotifier _phaseNotifier;

  @override
  void initState() {
    super.initState();
    // Taken now: ref cannot be read once the widget is disposed.
    _phaseNotifier = ref.read(recordingPhaseProvider.notifier);
  }

  /// The phase is reset only after this screen is gone. Resetting it while the
  /// screen is still on its way out (the page stays built during the exit
  /// transition) rebuilds it as the "recording" step, which would start a new
  /// take behind the user's back.
  @override
  void dispose() {
    final notifier = _phaseNotifier;
    Future<void>.microtask(() {
      try {
        notifier.reset();
      } catch (_) {
        // The container is already gone (app shutdown / test teardown).
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final durationSeconds = widget.durationSeconds;
    final phase = ref.watch(recordingPhaseProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        // Back during the take discards it, exactly like the × button.
        // After the take (breathing and later) it is already saved and
        // back just leaves.
        if (phase == RecordingPhase.recording) {
          // Once 完了 / auto-stop has begun the take is being saved: back
          // must not pretend to cancel it.
          if (ref.read(recordingProvider).isStopping) return;
          _cancelAndLeave(context, ref);
        } else {
          ref.read(soundManagerProvider).stopAll();
          _leave(context);
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: switch (phase) {
                  RecordingPhase.recording => _RecordingView(
                      durationSeconds: durationSeconds,
                      onCancel: () => _cancelAndLeave(context, ref),
                      onFinished: () async {
                        final sound = ref.read(soundManagerProvider);
                        await sound.stopAll();
                        sound.play(SoundId.bowlStrike);
                        HapticFeedback.mediumImpact();
                        ref.read(recordingPhaseProvider.notifier).nextPhase();
                      },
                    ),
                  RecordingPhase.breathing => BreathingDot(
                      onComplete: () {
                        ref.read(soundManagerProvider).stopAll();
                        ref.read(recordingPhaseProvider.notifier).nextPhase();
                      },
                    ),
                  RecordingPhase.miniInsight => MiniInsightCard(
                      onNext: () {
                        ref.read(recordingPhaseProvider.notifier).nextPhase();
                      },
                    ),
                  RecordingPhase.selfAssessment => SelfAssessmentChips(
                      onSelected: (assessment) async {
                        ref.read(soundManagerProvider).play(SoundId.drop);
                        HapticFeedback.selectionClick();
                        await ref
                            .read(recordingProvider.notifier)
                            .saveSelfAssessment(assessment.name);
                        // 保存の間に画面が閉じられていたら、ref は使わない。
                        if (!context.mounted) return;
                        ref.read(recordingPhaseProvider.notifier).nextPhase();
                      },
                      // Skipping the question goes straight home (one tap).
                      onSkip: () => _finishToHome(context, ref),
                    ),
                  RecordingPhase.quietWord => QuietWordText(
                      onComplete: () => _finishToHome(context, ref),
                    ),
                },
              ),
              // After the take (already saved) the steps can be skipped in one
              // tap. The self-assessment step has its own skip button.
              if (phase == RecordingPhase.breathing ||
                  phase == RecordingPhase.miniInsight ||
                  phase == RecordingPhase.quietWord)
                Positioned(
                  top: AppSpacing.sm,
                  right: AppSpacing.sm,
                  child: TextButton(
                    key: const ValueKey('recording-skip'),
                    onPressed: () => _finishToHome(context, ref),
                    child: Text(AppLocalizations.of(context).common_skip),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  bool _leaving = false;

  /// Ends the after-take steps and goes home. The take is already saved
  /// (the phases only start once saving has finished), so nothing is saved
  /// here. A second call (double tap, or the step finishing at the same time)
  /// does nothing. The phase is reset in [dispose].
  void _finishToHome(BuildContext context, WidgetRef ref) {
    if (_leaving) return;
    _leaving = true;
    ref.read(soundManagerProvider).stopAll();
    ref.read(homeProvider.notifier).refreshData();
    context.go('/home');
  }

  /// Discards the take in progress (no analysis, no record, no voice clip,
  /// temp WAV deleted) and leaves the screen.
  void _cancelAndLeave(BuildContext context, WidgetRef ref) {
    // cancelRecording resets the state synchronously; the rest (stopping the
    // recorder, deleting the file) finishes in the background.
    ref.read(recordingProvider.notifier).cancelRecording();
    ref.read(soundManagerProvider).stopAll();
    _leave(context);
  }

  /// Pops when the screen was pushed (home); otherwise — opened with
  /// `go('/recording')`, e.g. the onboarding first recording — there is
  /// nothing to pop, so go home.
  void _leave(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }
}

class _RecordingView extends ConsumerStatefulWidget {
  final int durationSeconds;
  final VoidCallback onCancel;
  final VoidCallback onFinished;

  const _RecordingView({
    required this.durationSeconds,
    required this.onCancel,
    required this.onFinished,
  });

  @override
  ConsumerState<_RecordingView> createState() => _RecordingViewState();
}

class _RecordingViewState extends ConsumerState<_RecordingView> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    // Defer recording start to after the first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_started && mounted) {
        _started = true;
        final duration = Duration(seconds: widget.durationSeconds);
        ref.read(recordingProvider.notifier).startRecording(duration: duration);
        ref.read(soundManagerProvider).play(SoundId.breathe, loop: true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final recordingState = ref.watch(recordingProvider);
    final elapsed = recordingState.elapsed;
    final total = recordingState.totalDuration;

    // Auto-complete when recording stops (totalDuration reached).
    ref.listen<RecordingState>(recordingProvider, (prev, next) {
      // A cancelled take (× / back) is not "finished": never move on.
      if (prev?.isRecording == true && next.isFinished) {
        widget.onFinished();
      }
    });

    final elapsedStr = _formatDuration(elapsed);
    final totalStr = _formatDuration(total);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        children: [
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: Alignment.topRight,
            child: IconButton(
              icon: const Icon(Icons.close),
              tooltip: l10n.recording_cancel,
              onPressed: recordingState.isStopping ? null : widget.onCancel,
            ),
          ),
          const Spacer(),
          const WaveformVisualizer(),
          const SizedBox(height: AppSpacing.md),
          Text(
            '$elapsedStr / $totalStr',
            style: AppTypography.body.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          const ArcProgress(),
          const SizedBox(height: AppSpacing.lg),
          ElevatedButton.icon(
            onPressed: recordingState.isStopping
                ? null
                : () {
                    ref.read(recordingProvider.notifier).stopRecording();
                    // onFinished is triggered by ref.listen above when isRecording becomes false
                  },
            icon: const Icon(Icons.stop),
            label: Text(l10n.recording_done),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              // Without this the label and icon use the primary color too
              // and disappear into the button.
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              ),
            ),
          ),
          const Spacer(),
        ],
      ),
    );
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString();
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
