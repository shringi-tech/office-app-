import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/image_helper.dart';
import '../../../../core/services/localization_service.dart';
import '../bloc/feed_bloc.dart';

class CreatePostPage extends StatefulWidget {
  const CreatePostPage({super.key});

  @override
  State<CreatePostPage> createState() => _CreatePostPageState();
}

class _CreatePostPageState extends State<CreatePostPage> {
  final _textController = TextEditingController();
  File? _selectedImage;
  File? _selectedVideo;
  bool _isCompressing = false;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    setState(() {
      _isCompressing = true;
    });

    try {
      final file = await ImageHelper.pickAndCompress(source: source);
      if (file != null) {
        setState(() {
          _selectedImage = file;
          _selectedVideo = null;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load image: $e'), backgroundColor: AppTheme.errorRed),
      );
    } finally {
      setState(() {
        _isCompressing = false;
      });
    }
  }

  Future<void> _pickVideo(ImageSource source) async {
    setState(() {
      _isCompressing = true;
    });

    try {
      final pickedFile = await ImagePicker().pickVideo(source: source);
      if (pickedFile != null) {
        setState(() {
          _selectedVideo = File(pickedFile.path);
          _selectedImage = null;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load video: $e'), backgroundColor: AppTheme.errorRed),
      );
    } finally {
      setState(() {
        _isCompressing = false;
      });
    }
  }

  void _submit() {
    if (_textController.text.trim().isEmpty && _selectedImage == null && _selectedVideo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Post content cannot be empty.')),
      );
      return;
    }

    context.read<FeedBloc>().add(
          FeedCreatePostRequested(
            text: _textController.text.trim(),
            image: _selectedImage,
            video: _selectedVideo,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final loc = LocalizationService.instance;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(loc.translate('Create Post')),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: Center(
              child: ElevatedButton(
                onPressed: _submit,
                style: ElevatedButton.styleFrom(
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
      body: BlocConsumer<FeedBloc, FeedState>(
        listener: (context, state) {
          if (state is FeedActionSuccess && state.actionType == 'create') {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Post published successfully!'),
                backgroundColor: AppTheme.secondaryLightGreen,
              ),
            );
            Navigator.pop(context);
          } else if (state is FeedError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.message), backgroundColor: AppTheme.errorRed),
            );
          }
        },
        builder: (context, state) {
          final isPosting = state is FeedActionInProgress;
          final showLoading = isPosting || _isCompressing;

          return Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Text Input
                    TextField(
                      controller: _textController,
                      maxLines: 6,
                      decoration: InputDecoration(
                        hintText: loc.translate("Write something funny or dramatic..."),
                        filled: false,
                        border: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                      style: theme.textTheme.bodyLarge?.copyWith(fontSize: 18),
                    ),
                    const SizedBox(height: 24),

                    // Media Preview
                    if (_selectedImage != null) ...[
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: kIsWeb
                                ? Image.network(
                                    _selectedImage!.path,
                                    width: double.infinity,
                                    height: 250,
                                    fit: BoxFit.cover,
                                  )
                                : Image.file(
                                    _selectedImage!,
                                    width: double.infinity,
                                    height: 250,
                                    fit: BoxFit.cover,
                                  ),
                          ),
                          Positioned(
                            right: 8,
                            top: 8,
                            child: IconButton(
                              icon: const Icon(Icons.cancel_rounded, color: Colors.white, size: 30),
                              onPressed: () {
                                setState(() {
                                  _selectedImage = null;
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                    ] else if (_selectedVideo != null) ...[
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: double.infinity,
                            height: 200,
                            decoration: BoxDecoration(
                              color: Colors.black87,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.grey[800]!, width: 1.5),
                            ),
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.video_library_rounded, color: AppTheme.secondaryLightGreen, size: 50),
                                SizedBox(height: 8),
                                Text(
                                  'Video Selected for Upload',
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            right: 8,
                            top: 8,
                            child: IconButton(
                              icon: const Icon(Icons.cancel_rounded, color: Colors.white, size: 30),
                              onPressed: () {
                                setState(() {
                                  _selectedVideo = null;
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                    ],

                    // Media selection buttons row
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _pickImage(ImageSource.gallery),
                            icon: const Icon(Icons.photo_library_rounded),
                            label: Text(loc.translate('Pick Photo/Video')),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _pickVideo(ImageSource.gallery),
                            icon: const Icon(Icons.video_call_rounded, color: AppTheme.secondaryLightGreen),
                            label: Text(loc.translate('Pick Photo/Video')),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.secondaryLightGreen,
                              side: const BorderSide(color: AppTheme.secondaryLightGreen, width: 1.5),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Full screen loading indicator
              if (showLoading)
                Container(
                  color: Colors.black.withOpacity(0.3),
                  child: Center(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 24.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primarySkyBlue),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _isCompressing ? 'Compressing Image...' : 'Uploading Post...',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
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
