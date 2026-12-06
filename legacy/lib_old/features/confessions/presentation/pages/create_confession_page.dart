import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/localization_service.dart';
import '../bloc/confession_bloc.dart';

class CreateConfessionPage extends StatefulWidget {
  const CreateConfessionPage({super.key});

  @override
  State<CreateConfessionPage> createState() => _CreateConfessionPageState();
}

class _CreateConfessionPageState extends State<CreateConfessionPage> {
  final _textController = TextEditingController();
  bool _savedToActivity = false;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_textController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Confession text cannot be empty.')),
      );
      return;
    }
    
    // Show a confirmation dialog emphasizing the real-name prohibition policy
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppTheme.errorRed),
              SizedBox(width: 8),
              Text('Posting Disclaimer'),
            ],
          ),
          content: const Text(
            'Important: Do not mention the real name of any company or individual in your anonymous confessions. Please use fictional names or generalize instead.\n\nAre you sure you want to publish this?',
            style: TextStyle(height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.secondaryLightGreen),
              onPressed: () {
                Navigator.pop(context);
                context.read<ConfessionBloc>().add(
                  ConfessionCreateRequested(
                    _textController.text.trim(),
                    savedToActivity: _savedToActivity,
                  ),
                );
              },
              child: const Text('Publish'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final loc = LocalizationService.instance;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(loc.translate('Post Vent')),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: Center(
              child: ElevatedButton(
                onPressed: _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.secondaryLightGreen,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  minimumSize: Size.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(loc.translate('Post'), style: const TextStyle(fontSize: 14)),
              ),
            ),
          ),
        ],
      ),
      body: BlocConsumer<ConfessionBloc, ConfessionState>(
        listener: (context, state) {
          if (state is ConfessionActionSuccess && state.actionType == 'create') {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Confession posted anonymously! 🎭'),
                backgroundColor: AppTheme.secondaryLightGreen,
              ),
            );
            Navigator.pop(context);
          } else if (state is ConfessionError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.message), backgroundColor: AppTheme.errorRed),
            );
          }
        },
        builder: (context, state) {
          final isLoading = state is ConfessionActionInProgress;

          return Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Privacy Notice
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.secondaryLightGreen.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.secondaryLightGreen.withOpacity(0.2)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.privacy_tip_outlined, color: AppTheme.secondaryLightGreen),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Identity is 100% hidden. Your post is published with "Anonymous 🎭" and a random bot avatar.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: AppTheme.textPrimary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Fictional / Warning Disclaimer Notice
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.errorRed.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.errorRed.withOpacity(0.2)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded, color: AppTheme.errorRed),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'DO NOT use real company names or real person names in your confessions. Use fictional or generalized terms.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: AppTheme.textPrimary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Input Field
                    Expanded(
                      child: TextField(
                        controller: _textController,
                        maxLines: null,
                        keyboardType: TextInputType.multiline,
                        enabled: !isLoading,
                        decoration: InputDecoration(
                          hintText: loc.translate("Write a confession..."),
                          filled: false,
                          border: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontSize: 18,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                    const Divider(),
                    SwitchListTile.adaptive(
                      title: Text(loc.translate('Save confession to private Activity Log?')),
                      subtitle: const Text('Keeps a private history of this vent in your profile. Invisible to everyone else.'),
                      value: _savedToActivity,
                      activeColor: AppTheme.secondaryLightGreen,
                      onChanged: isLoading ? null : (val) {
                        setState(() {
                          _savedToActivity = val;
                        });
                      },
                    ),
                  ],
                ),
              ),

              if (isLoading)
                Container(
                  color: Colors.black.withOpacity(0.3),
                  child: const Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(AppTheme.secondaryLightGreen),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
