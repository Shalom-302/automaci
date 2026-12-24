import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/config/app_theme.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/phone.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../../data/datasources/auth_remote_data_source_mock.dart';
import '../../domain/entities/otp_challenge.dart';
import '../../../../core/routing/app_routes.dart';
import '../controllers/auth_controller.dart';
import '../controllers/auth_state.dart';
import '../widgets/auth_form_field.dart';

/// Les trois étapes du tunnel de connexion.
enum _Step { phone, code, name }

/// Écran de connexion SANS mot de passe.
///
/// 1. L'utilisateur saisit son numéro WhatsApp.
/// 2. Il reçoit un code à 6 chiffres sur WhatsApp et le saisit.
/// 3. À la première connexion seulement, il indique son nom complet.
///
/// Il n'y a pas d'écran d'inscription : le compte est créé au premier code
/// validé.
///
/// [ConsumerStatefulWidget] : un widget à état (les contrôleurs de champs,
/// le compte à rebours) qui sait aussi lire des providers Riverpod via `ref`.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phoneController = TextEditingController();
  final _codeController = TextEditingController();
  final _nameController = TextEditingController();

  /// Accusé d'envoi du code : non nul = on est à l'étape « code ».
  OtpChallenge? _challenge;

  /// Secondes restantes avant de pouvoir redemander un code.
  int _resendIn = 0;
  Timer? _timer;

  @override
  void dispose() {
    // Toujours libérer les contrôleurs et le minuteur (fuites mémoire).
    _timer?.cancel();
    _phoneController.dispose();
    _codeController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  AuthController get _auth => ref.read(authControllerProvider.notifier);

  /// Lance le compte à rebours du bouton « Renvoyer le code ».
  void _startCountdown(int seconds) {
    _timer?.cancel();
    setState(() => _resendIn = seconds);
    if (seconds <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() => _resendIn -= 1);
      if (_resendIn <= 0) timer.cancel();
    });
  }

  Future<void> _sendCode() async {
    FocusScope.of(context).unfocus();
    final challenge = await _auth.requestOtp(_phoneController.text);
    if (!mounted || challenge == null) return;
    _codeController.clear();
    setState(() => _challenge = challenge);
    _startCountdown(challenge.resendIn);
  }

  Future<void> _resendCode() async {
    final current = _challenge;
    if (current == null || _resendIn > 0) return;
    final challenge = await _auth.requestOtp('+${current.phone}');
    if (!mounted || challenge == null) return;
    _codeController.clear();
    setState(() => _challenge = challenge);
    _startCountdown(challenge.resendIn);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Nouveau code demandé.')),
    );
  }

  Future<void> _verifyCode() async {
    final challenge = _challenge;
    // Garde-fou : la saisie du 6e chiffre et la touche « Valider » peuvent
    // déclencher deux appels ; un seul doit partir.
    if (challenge == null || ref.read(authControllerProvider).isSubmitting) {
      return;
    }
    FocusScope.of(context).unfocus();
    // En cas de succès, c'est le routeur qui prend la main : accueil, ou
    // étape « nom » si le profil est incomplet.
    await _auth.verifyOtp(phone: challenge.phone, code: _codeController.text);
  }

  Future<void> _saveName() async {
    FocusScope.of(context).unfocus();
    await _auth.completeProfile(_nameController.text);
  }

  /// Retour à la saisie du numéro (le numéro saisi est conservé).
  void _editPhone() {
    _timer?.cancel();
    _auth.clearError();
    setState(() {
      _challenge = null;
      _resendIn = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    // `watch` : on se reconstruit à chaque changement de l'état d'auth.
    // Session ouverte et profil complet : on quitte l'écran nous-mêmes. Il a
    // été ouvert par `push` au-dessus de l'accueil, et la redirection du
    // routeur ne retire pas une page empilée : sans cela l'écran du code
    // resterait affiché alors que la connexion a réussi.
    ref.listen(authControllerProvider, (previous, next) {
      if (next.status == AuthStatus.authenticated && !next.needsProfile) {
        context.go(AppRoutes.home);
      }
    });
    final authState = ref.watch(authControllerProvider);
    final textTheme = Theme.of(context).textTheme;

    // L'étape affichée se DÉDUIT de l'état : session ouverte sans nom →
    // étape « nom » ; code demandé → étape « code » ; sinon le numéro.
    final step = authState.needsProfile
        ? _Step.name
        : (_challenge != null ? _Step.code : _Step.phone);

    return PopScope(
      // Le bouton retour du téléphone ramène à l'étape précédente.
      canPop: step == _Step.phone,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && step == _Step.code) _editPhone();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(step == _Step.name ? 'Bienvenue' : 'Connexion'),
          automaticallyImplyLeading: step == _Step.phone,
          leading: step == _Step.code
              ? IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  tooltip: 'Modifier le numéro',
                  onPressed: authState.isSubmitting ? null : _editPhone,
                )
              : null,
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: AppLogo(size: 52)),
                  const SizedBox(height: 20),
                  ...switch (step) {
                    _Step.phone => _buildPhoneStep(textTheme, authState.isSubmitting),
                    _Step.code => _buildCodeStep(textTheme, authState.isSubmitting),
                    _Step.name => _buildNameStep(textTheme, authState.isSubmitting),
                  },
                  if (authState.errorMessage != null) ...[
                    const SizedBox(height: 14),
                    _ErrorBanner(message: authState.errorMessage!),
                  ],
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: authState.isSubmitting
                        ? null
                        : switch (step) {
                            _Step.phone => _sendCode,
                            _Step.code => _verifyCode,
                            _Step.name => _saveName,
                          },
                    child: authState.isSubmitting
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            switch (step) {
                              _Step.phone => 'Recevoir mon code',
                              _Step.code => 'Valider le code',
                              _Step.name => 'Continuer',
                            },
                          ),
                  ),
                  ...switch (step) {
                    _Step.phone => _buildPhoneFooter(textTheme),
                    _Step.code => _buildCodeFooter(authState.isSubmitting),
                    _Step.name => [
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: authState.isSubmitting ? null : _auth.logout,
                          child: const Text('Utiliser un autre numéro'),
                        ),
                      ],
                  },
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- Étape 1 : numéro WhatsApp ---

  List<Widget> _buildPhoneStep(TextTheme textTheme, bool busy) {
    return [
      Text(
        'Votre numéro WhatsApp',
        textAlign: TextAlign.center,
        style: textTheme.titleLarge,
      ),
      const SizedBox(height: 8),
      Text(
        'Entrez votre numéro : un code de connexion vous est envoyé sur WhatsApp. '
        'Pas de mot de passe à retenir.',
        textAlign: TextAlign.center,
        style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
      ),
      const SizedBox(height: 24),
      AuthFormField(
        controller: _phoneController,
        label: 'Numéro WhatsApp',
        hintText: '07 00 00 00 00',
        helperText: 'Côte d\'Ivoire (+225) par défaut. Depuis l\'étranger, '
            'commencez par l\'indicatif : +33, +1…',
        icon: Icons.phone_outlined,
        keyboardType: TextInputType.phone,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.telephoneNumber],
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ().-]')),
          LengthLimitingTextInputFormatter(25),
        ],
        enabled: !busy,
        onChanged: (_) => _auth.clearError(),
        onSubmitted: (_) => _sendCode(),
      ),
    ];
  }

  List<Widget> _buildPhoneFooter(TextTheme textTheme) {
    // Aide affichée uniquement en mode données simulées.
    if (!AppEnvironment.useMockData) return const [];
    return [
      const SizedBox(height: 20),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.infoBg,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Mode démonstration : numéros d\'essai',
              style: textTheme.labelLarge
                  ?.copyWith(color: AppColors.infoFg),
            ),
            const SizedBox(height: 6),
            for (final account in AuthRemoteDataSourceMock.demoAccounts)
              _DemoAccount(
                label: account.roleLabel,
                phone: account.phone.substring(3),
                onUse: (phone) {
                  _phoneController.text = phone;
                  _auth.clearError();
                },
              ),
            const SizedBox(height: 4),
            Text(
              'Un autre numéro crée un nouveau compte acheteur.',
              style: textTheme.bodySmall
                  ?.copyWith(color: AppColors.infoFg),
            ),
          ],
        ),
      ),
    ];
  }

  // --- Étape 2 : code reçu ---

  List<Widget> _buildCodeStep(TextTheme textTheme, bool busy) {
    return [
      Text(
        'Saisissez votre code',
        textAlign: TextAlign.center,
        style: textTheme.titleLarge,
      ),
      const SizedBox(height: 8),
      Text(
        'Saisissez le code à ${AppConstants.otpLength} chiffres reçu sur '
        'WhatsApp au ${formatPhone(_challenge?.phone)}, ou votre code '
        'd\'accès administrateur.',
        textAlign: TextAlign.center,
        style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
      ),
      if (AppEnvironment.useMockData) ...[
        const SizedBox(height: 8),
        Text(
          'Mode démonstration : saisissez '
          '${AuthRemoteDataSourceMock.demoCode}.',
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(color: AppColors.infoFg),
        ),
      ],
      const SizedBox(height: 24),
      AuthFormField(
        controller: _codeController,
        label: 'Code reçu',
        hintText: '• • • • • •',
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.oneTimeCode],
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(AppConstants.otpLength),
        ],
        autofocus: true,
        enabled: !busy,
        textAlign: TextAlign.center,
        style: AppTheme.display(size: 24).copyWith(letterSpacing: 8),
        onChanged: (value) {
          _auth.clearError();
          // Le code complet est validé sans appui supplémentaire.
          if (value.length == AppConstants.otpLength) _verifyCode();
        },
        onSubmitted: (_) => _verifyCode(),
      ),
    ];
  }

  List<Widget> _buildCodeFooter(bool busy) {
    return [
      const SizedBox(height: 6),
      TextButton(
        onPressed: busy || _resendIn > 0 ? null : _resendCode,
        child: Text(
          _resendIn > 0
              ? 'Renvoyer le code dans $_resendIn s'
              : 'Renvoyer le code',
        ),
      ),
      TextButton(
        onPressed: busy ? null : _editPhone,
        child: const Text('Modifier le numéro'),
      ),
    ];
  }

  // --- Étape 3 : nom complet (première connexion) ---

  List<Widget> _buildNameStep(TextTheme textTheme, bool busy) {
    return [
      Text(
        'Votre nom complet',
        textAlign: TextAlign.center,
        style: textTheme.titleLarge,
      ),
      const SizedBox(height: 8),
      Text(
        'Il nous permet de vous reconnaître et de personnaliser votre espace.',
        textAlign: TextAlign.center,
        style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
      ),
      const SizedBox(height: 24),
      AuthFormField(
        controller: _nameController,
        label: 'Nom complet',
        hintText: 'Ex. Kouamé Yao',
        icon: Icons.person_outline_rounded,
        keyboardType: TextInputType.name,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.name],
        inputFormatters: [LengthLimitingTextInputFormatter(120)],
        autofocus: true,
        enabled: !busy,
        onChanged: (_) => _auth.clearError(),
        onSubmitted: (_) => _saveName(),
      ),
    ];
  }
}

/// Message d'erreur affiché sous le champ, annoncé aux lecteurs d'écran.
class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline_rounded,
                size: 20, color: scheme.onErrorContainer),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: scheme.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Une ligne « numéro d'essai » avec un bouton qui remplit le champ.
class _DemoAccount extends StatelessWidget {
  const _DemoAccount({
    required this.label,
    required this.phone,
    required this.onUse,
  });

  final String label;
  final String phone;
  final ValueChanged<String> onUse;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            '$label : $phone',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: AppColors.infoFg),
          ),
        ),
        TextButton(
          onPressed: () => onUse(phone),
          child: const Text('Utiliser'),
        ),
      ],
    );
  }
}
