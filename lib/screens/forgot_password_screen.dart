import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kita_kerja/controllers/auth_controller.dart';
import 'package:kita_kerja/layouts/auth_layout.dart';
import 'package:kita_kerja/core/utils/utils.dart';
import 'package:kita_kerja/widgets/brand_header.dart';
import 'package:kita_kerja/widgets/neo_components.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _handleResetPassword() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_newPasswordController.text != _confirmPasswordController.text) {
      Utils.toast(
        context,
        'Konfirmasi kata sandi baru tidak sesuai!',
        ToastificationType.error,
        Icons.close,
        Utils.neoRed,
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final ok = await context.read<AuthController>().resetPasswordByEmail(
        email: _emailController.text.trim(),
        newPassword: _newPasswordController.text,
      );
      if (!mounted) return;
      setState(() => _isLoading = false);

      if (ok) {
        Navigator.pushReplacementNamed(context, '/forgot-password-success');
      }
    } catch (err) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      final cleanMsg = err.toString().replaceFirst('Exception: ', '');
      Utils.toast(
        context,
        cleanMsg,
        ToastificationType.error,
        Icons.close,
        Utils.neoRed,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Forgot Password Form',
      child: Container(
        padding: const EdgeInsets.all(28),
        decoration: const BoxDecoration(
          color: Utils.neoCream,
          borderRadius: BorderRadius.zero,
          border: Utils.borderW,
          boxShadow: Utils.shadowLg,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const BrandHeader(),
              const SizedBox(height: 20),
              Text(
                'Atur Ulang Kata Sandi',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Utils.neoBlack,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Masukkan email akun terdaftar dan kata sandi baru Anda untuk memulihkan akses.',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Utils.neoBlack,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              NeoTextField(
                label: 'Email Terdaftar',
                placeholder: 'nama@perusahaan.com',
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Email wajib diisi';
                  }
                  if (!val.contains('@')) {
                    return 'Format email tidak valid';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              NeoTextField(
                label: 'Kata Sandi Baru',
                placeholder: 'Minimal 8 karakter',
                controller: _newPasswordController,
                isPassword: true,
                validator: (val) {
                  if (val == null || val.isEmpty) {
                    return 'Kata sandi baru wajib diisi';
                  }
                  if (val.length < 8) {
                    return 'Kata sandi minimal 8 karakter';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              NeoTextField(
                label: 'Konfirmasi Kata Sandi Baru',
                placeholder: 'Ulangi kata sandi baru',
                controller: _confirmPasswordController,
                isPassword: true,
                validator: (val) {
                  if (val == null || val.isEmpty) {
                    return 'Konfirmasi kata sandi wajib diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              NeoButton(
                text: 'ATUR ULANG KATA SANDI',
                isFullWidth: true,
                variant: NeoButtonVariant.primary,
                isLoading: _isLoading,
                onPressed: _handleResetPassword,
              ),
              const SizedBox(height: 20),
              Center(
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () {
                      Navigator.pop(context);
                    },
                    child: Text(
                      'Kembali ke Login',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Utils.neoBlack,
                        decoration: TextDecoration.underline,
                        decorationThickness: 2,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
