import 'package:material_ui/material_ui.dart';

import 'package:openplants/core/app_scope.dart';
import 'package:openplants/l10n/l10n_x.dart';
import 'package:openplants/pages/model_info/model_info_page.dart';
import 'package:openplants/widgets/app_segmented_triple_control.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _pageController = PageController();
  int _pageIndex = 0;
  bool _hydrated = false;

  // 0 = system, 1 = light, 2 = dark
  int _selectedTheme = 0;
  bool _useSystemTextScaling = false;

  Future<void> _openModelInfo() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ModelInfoPage()));
  }

  Future<void> _applySettings() async {
    final settingsController = AppScope.of(context).settings;
    final settings = settingsController.settings;

    final useSystemDarkmode = _selectedTheme == 0;
    final useDarkmode = _selectedTheme == 2;

    await _saveSettings(
      () => settingsController.update(
        settings.copyWith(
          useSystemDarkmode: useSystemDarkmode,
          useDarkmode: useDarkmode,
          useSystemTextScaling: _useSystemTextScaling,
          didCompleteOnboarding: true,
        ),
      ),
    );
  }

  Future<void> _applyPreviewSettings() async {
    final settingsController = AppScope.of(context).settings;
    final settings = settingsController.settings;

    final useSystemDarkmode = _selectedTheme == 0;
    final useDarkmode = _selectedTheme == 2;

    await _saveSettings(
      () => settingsController.update(
        settings.copyWith(
          useSystemDarkmode: useSystemDarkmode,
          useDarkmode: useDarkmode,
          useSystemTextScaling: _useSystemTextScaling,
        ),
      ),
    );
  }

  Future<void> _saveSettings(Future<void> Function() save) async {
    try {
      await save();
    } catch (error) {
      debugPrint('Failed to save app settings: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(context.l10n.unexpectedError)));
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = AppScope.of(context).settings.settings;

    if (!_hydrated) {
      _selectedTheme = settings.useSystemDarkmode
          ? 0
          : settings.useDarkmode
          ? 2
          : 1;
      _useSystemTextScaling = settings.useSystemTextScaling;
      _hydrated = true;
    }

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: Center(
        child: SizedBox(
          width: MediaQuery.of(context).size.shortestSide >= 600 ? 550 : null,
          child: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: PageView(
                    controller: _pageController,
                    onPageChanged: (idx) => setState(() => _pageIndex = idx),
                    children: [
                      // Page 0: Intro
                      Padding(
                        padding: const EdgeInsets.fromLTRB(30, 60, 30, 30),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(context.l10n.appTitle, style: theme.textTheme.displayMedium),
                            const SizedBox(height: 10),
                            Text(context.l10n.onboardingIntroBody, style: theme.textTheme.bodyMedium),
                            const SizedBox(height: 30),
                            Text(context.l10n.onboardingIntroHint, style: theme.textTheme.labelSmall),
                            const SizedBox(height: 24),
                            const _PrivacySummaryBadges(),
                          ],
                        ),
                      ),
                      // Page 1: Privacy
                      const _PrivacyPage(),
                      // Page 2: Preferences
                      Padding(
                        padding: const EdgeInsets.fromLTRB(30, 60, 30, 30),
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(context.l10n.onboardingPreferencesTitle, style: theme.textTheme.displayMedium),
                              const SizedBox(height: 20),
                              Text(context.l10n.themeLabel, style: theme.textTheme.headlineSmall),
                              const SizedBox(height: 10),
                              AppSegmentedTripleControl(
                                leftTitle: context.l10n.themeSystem,
                                centerTitle: context.l10n.themeLight,
                                rightTitle: context.l10n.themeDark,
                                initialSelection: _selectedTheme,
                                onChanged: (selected) async {
                                  setState(() => _selectedTheme = selected);
                                  await _applyPreviewSettings();
                                },
                              ),
                              const SizedBox(height: 24),
                              Text(context.l10n.accessibilityLabel, style: theme.textTheme.headlineSmall),
                              const SizedBox(height: 10),
                              SwitchListTile.adaptive(
                                contentPadding: EdgeInsets.zero,
                                title: Text(context.l10n.useSystemTextScaling),
                                value: _useSystemTextScaling,
                                onChanged: (val) async {
                                  setState(() => _useSystemTextScaling = val);
                                  await _applyPreviewSettings();
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Page 3: Optional plant identification setup
                      Padding(
                        padding: const EdgeInsets.fromLTRB(30, 60, 30, 30),
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(context.l10n.onboardingModelSetupTitle, style: theme.textTheme.displayMedium),
                              const SizedBox(height: 16),
                              Text(context.l10n.onboardingModelSetupBody, style: theme.textTheme.bodyMedium),
                              const SizedBox(height: 24),
                              FilledButton.icon(
                                onPressed: _openModelInfo,
                                icon: const Icon(Icons.download),
                                label: Text(context.l10n.onboardingModelSetupDownload),
                              ),
                              TextButton(onPressed: _applySettings, child: Text(context.l10n.onboardingModelSetupSkip)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                  child: Row(
                    children: [
                      TextButton(
                        onPressed: _pageIndex == 0
                            ? null
                            : () => _pageController.previousPage(
                                duration: const Duration(milliseconds: 200),
                                curve: Curves.easeOut,
                              ),
                        child: Text(context.l10n.back),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed: () async {
                          if (_pageIndex < 3) {
                            await _pageController.nextPage(
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeOut,
                            );
                            return;
                          }
                          await _applySettings();
                        },
                        child: Text(_pageIndex == 3 ? context.l10n.finish : context.l10n.next),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PrivacyPage extends StatelessWidget {
  const _PrivacyPage();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(30, 60, 30, 30),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.l10n.onboardingPrivacyTitle, style: theme.textTheme.displayMedium),
            const SizedBox(height: 24),
            _PrivacyPromiseRow(
              icon: Icons.phonelink_off_outlined,
              heading: context.l10n.onboardingPrivacyWorksLocally,
              body: context.l10n.onboardingPrivacyWorksLocallyBody,
            ),
            const SizedBox(height: 16),
            _PrivacyPromiseRow(
              icon: Icons.person_off_outlined,
              heading: context.l10n.onboardingPrivacyNoAccount,
              body: context.l10n.onboardingPrivacyNoAccountBody,
            ),
            const SizedBox(height: 16),
            _PrivacyPromiseRow(
              icon: Icons.cloud_off_outlined,
              heading: context.l10n.onboardingPrivacyPhotosPrivate,
              body: context.l10n.onboardingPrivacyPhotosPrivateBody,
            ),
            const SizedBox(height: 16),
            _PrivacyPromiseRow(
              icon: Icons.shield_outlined,
              heading: context.l10n.onboardingPrivacyNoThirdParties,
              body: context.l10n.onboardingPrivacyNoThirdPartiesBody,
            ),
          ],
        ),
      ),
    );
  }
}

class _PrivacyPromiseRow extends StatelessWidget {
  final IconData icon;
  final String heading;
  final String body;

  const _PrivacyPromiseRow({required this.icon, required this.heading, required this.body});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 28, color: theme.colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(heading, style: theme.textTheme.titleSmall),
              const SizedBox(height: 2),
              Text(body, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
      ],
    );
  }
}

class _PrivacySummaryBadges extends StatelessWidget {
  const _PrivacySummaryBadges();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final badgeStyle = theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    final badges = [
      (Icons.phonelink_off_outlined, context.l10n.onboardingPrivacyBadgeLocal),
      (Icons.person_off_outlined, context.l10n.onboardingPrivacyBadgeNoAccount),
      (Icons.cloud_off_outlined, context.l10n.onboardingPrivacyBadgePhotos),
      (Icons.shield_outlined, context.l10n.onboardingPrivacyBadgeNoTrackers),
    ];

    return Wrap(
      spacing: 12,
      runSpacing: 8,
      children: badges
          .map(
            (b) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(b.$1, size: 14, color: theme.colorScheme.primary),
                const SizedBox(width: 4),
                Text(b.$2, style: badgeStyle),
              ],
            ),
          )
          .toList(),
    );
  }
}
