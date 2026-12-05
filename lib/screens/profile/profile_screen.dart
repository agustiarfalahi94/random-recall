import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:random_recall/core/services/profile_service.dart';
import 'package:random_recall/l10n/app_localizations.dart';
import 'package:random_recall/services/display_name_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final ProfileService _profileService = ProfileService.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  late TextEditingController _nameController;
  late TextEditingController _emailController;

  bool _isEmailUser = false;
  bool _isLoading = true; // true until _loadProfileData() completes

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _emailController = TextEditingController(
      text: _auth.currentUser?.email ?? '',
    );
    _loadProfileData();
  }

  Future<void> _loadProfileData() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      final profile = await _profileService.getUserProfile();

      if (mounted) {
        setState(() {
          _nameController.text = profile?['name'] ?? '';
          _isEmailUser = user.providerData.any(
            (p) => p.providerId == 'password',
          );
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('ProfileScreen: Load profile failed: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _updateProfile() async {
    final l10n = AppLocalizations.of(context)!;
    final trimmedName = _nameController.text.trim();

    if (trimmedName.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.displayNameEmpty)));
      }
      return;
    }

    if (!DisplayNameService.isValidCharacters(trimmedName)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.displayNameInvalidCharacters)),
        );
      }
      return;
    }

    final hasProfanity = await DisplayNameService.checkProfanity(trimmedName);
    if (hasProfanity) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.displayNameProfanity)));
      }
      return;
    }

    setState(() => _isLoading = true);

    try {
      await _profileService.updateUserProfile(name: trimmedName);

      await _auth.currentUser?.reload();

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.profileUpdateSuccess)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.profileUpdateFailed)));
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _changePassword() async {
    final l10n = AppLocalizations.of(context)!;
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.changePasswordButton),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currentPasswordController,
              obscureText: true,
              decoration: InputDecoration(hintText: l10n.currentPasswordHint),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: newPasswordController,
              obscureText: true,
              decoration: InputDecoration(hintText: l10n.newPasswordHint),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: confirmPasswordController,
              obscureText: true,
              decoration: InputDecoration(hintText: l10n.confirmPasswordHint),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.deleteAccountCancel),
          ),
          FilledButton(
            onPressed: () async {
              final navigator = Navigator.of(context);
              final messenger = ScaffoldMessenger.of(context);
              if (newPasswordController.text !=
                  confirmPasswordController.text) {
                messenger.showSnackBar(
                  SnackBar(content: Text(l10n.passwordsDoNotMatch)),
                );
                return;
              }

              try {
                await _profileService.changePassword(
                  currentPassword: currentPasswordController.text,
                  newPassword: newPasswordController.text,
                );

                navigator.pop();
                messenger.showSnackBar(
                  SnackBar(content: Text(l10n.passwordChangedSuccess)),
                );
              } catch (e) {
                messenger.showSnackBar(
                  SnackBar(content: Text(l10n.passwordChangedFailed)),
                );
              }
            },
            child: Text(l10n.changePasswordConfirmAction),
          ),
        ],
      ),
    );
    currentPasswordController.dispose();
    newPasswordController.dispose();
    confirmPasswordController.dispose();
  }

  Future<void> _deleteAccount() async {
    final l10n = AppLocalizations.of(context)!;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteAccountButton),
        content: Text(l10n.deleteAccountWarning),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.deleteAccountCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.deleteAccountConfirm),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    // Route to the right re-auth based on provider.
    // Prefer email re-auth when both email and phone are linked.
    if (_isEmailUser) {
      await _reauthenticateEmail();
    } else {
      await _reauthenticateGoogle();
    }
  }

  Future<void> _reauthenticateEmail() async {
    final l10n = AppLocalizations.of(context)!;
    final passwordController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.confirmPasswordTitle),
        content: TextField(
          controller: passwordController,
          obscureText: true,
          decoration: InputDecoration(hintText: l10n.enterPasswordHint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.deleteAccountCancel),
          ),
          FilledButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final navigator = Navigator.of(context);
              try {
                navigator.pop();
                setState(() => _isLoading = true);

                await _profileService.deleteAccountEmailAuth(
                  passwordController.text,
                );

                messenger.showSnackBar(
                  SnackBar(content: Text(l10n.accountDeletedSuccess)),
                );
                navigator.pushNamedAndRemoveUntil('/', (_) => false);
              } catch (e) {
                messenger.showSnackBar(
                  SnackBar(content: Text(l10n.accountDeleteFailed)),
                );
              } finally {
                setState(() => _isLoading = false);
              }
            },
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    passwordController.dispose();
  }

  Future<void> _reauthenticateGoogle() async {
    final l10n = AppLocalizations.of(context)!;

    try {
      setState(() => _isLoading = true);

      await _profileService.deleteAccountGoogleAuth();

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.accountDeletedSuccess)));
        Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.accountDeleteFailed)));
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.profilePageTitle)),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Name field
                  TextField(
                    controller: _nameController,
                    maxLength: 50,
                    decoration: InputDecoration(
                      labelText: l10n.nameLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Email (read-only)
                  TextField(
                    controller: _emailController,
                    readOnly: true,
                    decoration: InputDecoration(
                      labelText: l10n.emailLabel,
                      hintText: _isEmailUser
                          ? l10n.emailAccountLabel
                          : l10n.googleAccountLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Update button
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _updateProfile,
                      child: Text(l10n.updateProfileButton),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Change password (email users only)
                  if (_isEmailUser)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: _changePassword,
                        child: Text(l10n.changePasswordButton),
                      ),
                    ),
                  if (_isEmailUser) const SizedBox(height: 16),

                  // Delete account button
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _deleteAccount,
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.red,
                      ),
                      child: Text(l10n.deleteAccountButton),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }
}
