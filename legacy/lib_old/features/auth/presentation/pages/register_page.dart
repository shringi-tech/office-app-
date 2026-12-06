import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/services/firebase_service.dart';
import '../../../../core/utils/image_helper.dart';
import '../bloc/auth_bloc.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _usernameController = TextEditingController();
  final _ageController = TextEditingController();
  final _otpController = TextEditingController();

  UserRole _selectedRole = UserRole.employee;
  bool _obscurePassword = true;

  bool _isOtpSent = false;
  bool _isSendingOtp = false;
  bool _isVerifyingOtp = false;
  int _resendCountdown = 60;
  Timer? _resendTimer;

  final List<String> _defaultAvatars = [
    'https://api.dicebear.com/7.x/avataaars/png?seed=Felix',
    'https://api.dicebear.com/7.x/avataaars/png?seed=Aneka',
    'https://api.dicebear.com/7.x/avataaars/png?seed=Jack',
    'https://api.dicebear.com/7.x/avataaars/png?seed=Sara',
    'https://api.dicebear.com/7.x/avataaars/png?seed=Luna',
  ];
  late String _selectedAvatarUrl;
  File? _customAvatarFile;

  Future<void> _pickCustomAvatar() async {
    try {
      final file = await ImageHelper.pickAndCompress(source: ImageSource.gallery);
      if (file != null) {
        setState(() {
          _customAvatarFile = file;
          _selectedAvatarUrl = file.path;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to pick avatar: $e'), backgroundColor: AppTheme.errorRed),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedAvatarUrl = _defaultAvatars[0];
  }

  void _startResendTimer() {
    _resendCountdown = 60;
    _resendTimer?.cancel();
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_resendCountdown == 0) {
        setState(() {
          _resendTimer?.cancel();
        });
      } else {
        setState(() {
          _resendCountdown--;
        });
      }
    });
  }

  Future<void> _sendOtp() async {
    if (_formKey.currentState?.validate() ?? false) {
      setState(() {
        _isSendingOtp = true;
      });
      try {
        final email = _emailController.text.trim();
        await FirebaseService.instance.sendEmailOtp(email);
        
        setState(() {
          _isOtpSent = true;
          _isSendingOtp = false;
        });
        _startResendTimer();

        if (!FirebaseService.instance.isRealFirebase) {
          final otp = FirebaseService.instance.mockEmailOtp;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Demo OTP sent: $otp (You can also use 123456)'),
              backgroundColor: AppTheme.primarySkyBlue,
              behavior: SnackBarBehavior.floating,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Verification code sent! (Check email, check Firestore "email_otps", or use fallback: 123456)'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 8),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (e) {
        setState(() {
          _isSendingOtp = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send OTP: $e'),
            backgroundColor: AppTheme.errorRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _verifyAndRegister() async {
    final enteredOtp = _otpController.text.trim();
    if (enteredOtp.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a 6-digit OTP'),
          backgroundColor: AppTheme.errorRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _isVerifyingOtp = true;
    });

    try {
      final email = _emailController.text.trim();
      final success = await FirebaseService.instance.verifyEmailOtp(email, enteredOtp);
      if (success) {
        setState(() {
          _isVerifyingOtp = false;
        });
        _submit();
      } else {
        setState(() {
          _isVerifyingOtp = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Invalid or expired OTP code. Please try again.'),
            backgroundColor: AppTheme.errorRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isVerifyingOtp = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Verification error: $e'),
          backgroundColor: AppTheme.errorRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _usernameController.dispose();
    _ageController.dispose();
    _otpController.dispose();
    _resendTimer?.cancel();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      context.read<AuthBloc>().add(
            AuthRegisterRequested(
              name: _nameController.text.trim(),
              email: _emailController.text.trim(),
              password: _passwordController.text.trim(),
              role: _selectedRole,
              organization: "",
              username: _usernameController.text.trim(),
              age: int.tryParse(_ageController.text.trim()) ?? 18,
              profilePicUrl: _selectedAvatarUrl,
            ),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: BlocConsumer<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is AuthAuthenticated) {
            Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
          } else if (state is AuthError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: AppTheme.errorRed,
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        },
        builder: (context, state) {
          final isLoading = state is AuthLoading;

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_isOtpSent) ...[
                      const SizedBox(height: 20),
                      Text(
                        'Verify Email ✉️',
                        style: theme.textTheme.headlineLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'We sent a 6-digit code to ${_emailController.text.trim()}. Please check your inbox.',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 32),
                      Text(
                        'Enter 6-Digit Code',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _otpController,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        decoration: const InputDecoration(
                          hintText: 'Enter OTP code',
                          prefixIcon: Icon(Icons.lock_clock_outlined),
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (_resendCountdown > 0)
                            Text(
                              'Resend code in ${_resendCountdown}s',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: AppTheme.textSecondary,
                              ),
                            )
                          else
                            TextButton(
                              onPressed: _isSendingOtp ? null : _sendOtp,
                              child: const Text('Resend OTP'),
                            ),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _isOtpSent = false;
                                _otpController.clear();
                              });
                            },
                            child: const Text('Edit Details'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 32),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: (_isVerifyingOtp || isLoading) ? null : _verifyAndRegister,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _selectedRole == UserRole.employee 
                                ? AppTheme.primarySkyBlue 
                                : AppTheme.secondaryLightGreen,
                          ),
                          child: (_isVerifyingOtp || isLoading)
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Verify & Create Account'),
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 20),
                      // Header Section
                      Text(
                        'Create Account 🚀',
                        style: theme.textTheme.headlineLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Connect with others under your work or college network.',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 32),               
                      // Segmented Role Selector
                      Text(
                        'Are you a Student or Employee?',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: ChoiceChip(
                              label: const Center(child: Text('🏢 Employee')),
                              selected: _selectedRole == UserRole.employee,
                              selectedColor: AppTheme.primarySkyBlue.withOpacity(0.2),
                              checkmarkColor: AppTheme.primarySkyBlue,
                              onSelected: (selected) {
                                if (selected) {
                                  setState(() {
                                    _selectedRole = UserRole.employee;
                                  });
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ChoiceChip(
                              label: const Center(child: Text('🎓 Student')),
                              selected: _selectedRole == UserRole.student,
                              selectedColor: AppTheme.secondaryLightGreen.withOpacity(0.2),
                              checkmarkColor: AppTheme.secondaryLightGreen,
                              onSelected: (selected) {
                                if (selected) {
                                  setState(() {
                                    _selectedRole = UserRole.student;
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Full Name Field
                      Text(
                        'Full Name',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _nameController,
                        keyboardType: TextInputType.name,
                        enabled: !isLoading && !_isSendingOtp,
                        decoration: const InputDecoration(
                          hintText: 'Enter your full name',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter your name';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),

                      // Username Field
                      Text(
                        'Username',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _usernameController,
                        keyboardType: TextInputType.text,
                        enabled: !isLoading && !_isSendingOtp,
                        decoration: const InputDecoration(
                          hintText: 'Enter your handle (e.g. alex_rivera)',
                          prefixIcon: Icon(Icons.alternate_email_rounded),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter a username';
                          }
                          if (value.trim().length < 3) {
                            return 'Username must be at least 3 characters';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),

                      // Age Field
                      Text(
                        'Age',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _ageController,
                        keyboardType: TextInputType.number,
                        enabled: !isLoading && !_isSendingOtp,
                        decoration: const InputDecoration(
                          hintText: 'Enter your age',
                          prefixIcon: Icon(Icons.cake_rounded),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter your age';
                          }
                          final parsed = int.tryParse(value);
                          if (parsed == null || parsed <= 0) {
                            return 'Please enter a valid age';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),

                      // Avatar Selection Field
                      Text(
                        'Select Avatar',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 70,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              // Custom Upload option
                              GestureDetector(
                                onTap: (isLoading || _isSendingOtp) ? null : _pickCustomAvatar,
                                child: Container(
                                  margin: const EdgeInsets.only(right: 12),
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: _customAvatarFile != null ? AppTheme.primarySkyBlue : Colors.grey[300]!,
                                      width: 3,
                                    ),
                                  ),
                                  child: CircleAvatar(
                                    radius: 28,
                                    backgroundColor: Colors.grey[100],
                                    backgroundImage: _customAvatarFile != null
                                        ? (kIsWeb ? NetworkImage(_customAvatarFile!.path) : FileImage(_customAvatarFile!)) as ImageProvider
                                        : null,
                                    child: _customAvatarFile == null
                                        ? const Icon(Icons.add_a_photo_rounded, color: AppTheme.textSecondary)
                                        : null,
                                  ),
                                ),
                              ),
                              // Default preset options
                              ..._defaultAvatars.map((avatarUrl) {
                                final isSelected = _selectedAvatarUrl == avatarUrl && _customAvatarFile == null;
                                return GestureDetector(
                                  onTap: (isLoading || _isSendingOtp) ? null : () {
                                    setState(() {
                                      _customAvatarFile = null;
                                      _selectedAvatarUrl = avatarUrl;
                                    });
                                  },
                                  child: Container(
                                    margin: const EdgeInsets.only(right: 12),
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: isSelected ? AppTheme.primarySkyBlue : Colors.transparent,
                                        width: 3,
                                      ),
                                      boxShadow: isSelected ? [
                                        BoxShadow(
                                          color: AppTheme.primarySkyBlue.withOpacity(0.4),
                                          blurRadius: 8,
                                          spreadRadius: 2,
                                        )
                                      ] : null,
                                    ),
                                    child: CircleAvatar(
                                      radius: 28,
                                      backgroundColor: Colors.grey[100],
                                      backgroundImage: NetworkImage(avatarUrl),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Email Field
                      Text(
                        'Email Address',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        enabled: !isLoading && !_isSendingOtp,
                        decoration: const InputDecoration(
                          hintText: 'Enter your email',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter your email';
                          }
                          if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value.trim())) {
                            return 'Please enter a valid email address';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),

                      // Password Field
                      Text(
                        'Password',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        enabled: !isLoading && !_isSendingOtp,
                        decoration: InputDecoration(
                          hintText: 'Create a password',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            ),
                            onPressed: () {
                              setState(() {
                                _obscurePassword = !_obscurePassword;
                              });
                            },
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter a password';
                          }
                          if (value.length < 6) {
                            return 'Password must be at least 6 characters';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 32),

                      // Submit Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: (_isSendingOtp || isLoading) ? null : _sendOtp,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _selectedRole == UserRole.employee 
                                ? AppTheme.primarySkyBlue 
                                : AppTheme.secondaryLightGreen,
                          ),
                          child: (_isSendingOtp || isLoading)
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Sign Up'),
                        ),
                      ),
                      const SizedBox(height: 24),
                      
                      // Redirect to Login
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Already have an account?',
                            style: theme.textTheme.bodyMedium,
                          ),
                          TextButton(
                            onPressed: (isLoading || _isSendingOtp)
                                ? null
                                : () => Navigator.pushReplacementNamed(context, AppRoutes.login),
                            child: const Text('Log In'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
