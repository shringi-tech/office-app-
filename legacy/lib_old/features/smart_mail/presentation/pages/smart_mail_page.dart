import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/shimmer_loader.dart';
import '../../../../core/services/localization_service.dart';
import '../bloc/smart_mail_bloc.dart';

class SmartMailPage extends StatefulWidget {
  const SmartMailPage({super.key});

  @override
  State<SmartMailPage> createState() => _SmartMailPageState();
}

class _SmartMailPageState extends State<SmartMailPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _inputController = TextEditingController();
  
  final List<MapEntry<String, String>> _generatedMailsList = [];
  String? _editingDraftId;
  int _currentVariation = 1;
  String _selectedLength = 'Medium';
  String _selectedMode = 'generate';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    context.read<SmartMailBloc>().add(SmartMailFetchDraftsRequested());
    _inputController.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _inputController.dispose();
    super.dispose();
  }

  void _refine() {
    if (_inputController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter text to refine.')),
      );
      return;
    }
    setState(() {
      _currentVariation = 1;
      _generatedMailsList.clear();
    });
    context.read<SmartMailBloc>().add(
          SmartMailRefineRequested(
            rawText: _inputController.text.trim(),
            variation: 1,
            length: _selectedLength,
            mode: _selectedMode,
          ),
        );
  }

  void _generateMore() {
    if (_inputController.text.trim().isEmpty) return;
    setState(() {
      _currentVariation++;
    });
    context.read<SmartMailBloc>().add(
          SmartMailRefineRequested(
            rawText: _inputController.text.trim(),
            variation: _currentVariation,
            length: _selectedLength,
            mode: _selectedMode,
          ),
        );
  }

  void _saveMailDraft(String refinedText, String tone) {
    if (_inputController.text.trim().isEmpty || refinedText.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cannot save empty draft.')),
      );
      return;
    }
    context.read<SmartMailBloc>().add(
          SmartMailSaveDraftRequested(
            originalText: _inputController.text.trim(),
            refinedText: refinedText,
            tone: tone,
            draftId: _editingDraftId,
          ),
        );
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
            SizedBox(width: 8),
            Text('Copied to clipboard! 📋'),
          ],
        ),
        backgroundColor: AppTheme.secondaryLightGreen,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Color _getTagColor(String tone) {
    final toneLower = tone.toLowerCase();
    if (toneLower.contains('decline') || toneLower.contains('refus') || toneLower.contains('alternative') || toneLower.contains('proposal')) {
      return Colors.orange[400]!;
    } else if (toneLower.contains('extension') || toneLower.contains('delay')) {
      return Colors.purple[300]!;
    } else if (toneLower.contains('status') || toneLower.contains('update') || toneLower.contains('summary')) {
      return AppTheme.primarySkyBlue;
    } else if (toneLower.contains('apology') || toneLower.contains('sorry') || toneLower.contains('regret')) {
      return AppTheme.secondaryLightGreen;
    } else if (toneLower.contains('leave') || toneLower.contains('absence') || toneLower.contains('sick')) {
      return Colors.teal[400]!;
    } else if (toneLower.contains('salary') || toneLower.contains('raise') || toneLower.contains('increment')) {
      return Colors.green[500]!;
    } else {
      return AppTheme.errorRed;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loc = LocalizationService.instance;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(
          loc.translate('AI Smart Mail'),
          style: theme.textTheme.headlineMedium?.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Custom Sliding Pill Tab Bar
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1E1E) : Colors.grey[200],
                borderRadius: BorderRadius.circular(30),
              ),
              child: TabBar(
                controller: _tabController,
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                indicator: BoxDecoration(
                  color: isDark ? AppTheme.primarySkyBlue : Colors.white,
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: [
                    if (!isDark)
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      )
                  ],
                ),
                labelColor: isDark ? Colors.black : AppTheme.primarySkyBlue,
                unselectedLabelColor: isDark ? Colors.white60 : AppTheme.textSecondary,
                labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.normal, fontSize: 13),
                tabs: [
                  Tab(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.auto_awesome_rounded, size: 16),
                        const SizedBox(width: 6),
                        Text(loc.translate('Refine AI')),
                      ],
                    ),
                  ),
                  Tab(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.drafts_rounded, size: 16),
                        const SizedBox(width: 6),
                        Text(loc.translate('Saved Drafts')),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Tab 1: Refiner Panel
                  BlocConsumer<SmartMailBloc, SmartMailState>(
                    listener: (context, state) {
                      if (state is SmartMailRefined) {
                        setState(() {
                          if (_currentVariation == 1) {
                            _generatedMailsList.clear();
                          }
                          for (var entry in state.refinedEmails.entries) {
                            if (!_generatedMailsList.any((e) => e.key == entry.key && e.value == entry.value)) {
                              _generatedMailsList.add(entry);
                            }
                          }
                        });
                      } else if (state is SmartMailActionSuccess && state.actionType == 'save') {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Row(
                              children: [
                                Icon(Icons.folder_shared_rounded, color: Colors.white, size: 20),
                                SizedBox(width: 8),
                                Text('Draft saved successfully! 📁'),
                              ],
                            ),
                            backgroundColor: AppTheme.secondaryLightGreen,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                        _editingDraftId = null;
                      } else if (state is SmartMailError) {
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
                      final isLoading = state is SmartMailLoading;

                      return SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 20.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 8),
                            // Header banner
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: isDark 
                                      ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                                      : [const Color(0xFFE0F2FE), const Color(0xFFF0F9FF)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isDark ? const Color(0xFF334155) : const Color(0xFFBAE6FD),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AppTheme.primarySkyBlue.withOpacity(0.2),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.rocket_launch_rounded, color: AppTheme.primarySkyBlue, size: 24),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          loc.translate('Smart AI Email Generator'),
                                          style: theme.textTheme.titleMedium?.copyWith(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                            color: isDark ? Colors.white : const Color(0xFF0369A1),
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          loc.translate('Write your raw prompt. AI will draft professional templates instantly.'),
                                          style: TextStyle(
                                            color: isDark ? Colors.white60 : const Color(0xFF0284C7),
                                            fontSize: 11.5,
                                            height: 1.3,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),

                            // AI Refinement Mode & Length Controls
                            Row(
                              children: [
                                // Mode Selector
                                Expanded(
                                  flex: 5,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        loc.translate('Refinement Mode'),
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                          color: isDark ? Colors.white70 : AppTheme.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: isDark ? const Color(0xFF1E1E1E) : Colors.grey[200],
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: DropdownButtonHideUnderline(
                                          child: DropdownButton<String>(
                                            value: _selectedMode,
                                            isExpanded: true,
                                            dropdownColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                                            items: [
                                              DropdownMenuItem(
                                                value: 'generate',
                                                child: Text(
                                                  loc.translate('Generate from Scratch'),
                                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                                ),
                                              ),
                                              DropdownMenuItem(
                                                value: 'correct',
                                                child: Text(
                                                  loc.translate('Correct & Improve Draft'),
                                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                                ),
                                              ),
                                            ],
                                            onChanged: isLoading ? null : (val) {
                                              if (val != null) {
                                                setState(() {
                                                  _selectedMode = val;
                                                  _generatedMailsList.clear();
                                                });
                                              }
                                            },
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                // Length Selector
                                Expanded(
                                  flex: 4,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        loc.translate('Output Length'),
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                          color: isDark ? Colors.white70 : AppTheme.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: isDark ? const Color(0xFF1E1E1E) : Colors.grey[200],
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: DropdownButtonHideUnderline(
                                          child: DropdownButton<String>(
                                            value: _selectedLength,
                                            isExpanded: true,
                                            dropdownColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                                            items: [
                                              DropdownMenuItem(
                                                value: 'Short',
                                                child: Text(
                                                  loc.translate('Short ⚡'),
                                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                                ),
                                              ),
                                              DropdownMenuItem(
                                                value: 'Medium',
                                                child: Text(
                                                  loc.translate('Medium 📄'),
                                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                                ),
                                              ),
                                              DropdownMenuItem(
                                                value: 'Long',
                                                child: Text(
                                                  loc.translate('Long 📚'),
                                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                                ),
                                              ),
                                            ],
                                            onChanged: isLoading ? null : (val) {
                                              if (val != null) {
                                                setState(() {
                                                  _selectedLength = val;
                                                  _generatedMailsList.clear();
                                                });
                                              }
                                            },
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),

                            // Raw Input Box Card
                            Container(
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isDark ? Colors.white10 : Colors.grey[200]!,
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  if (!isDark)
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.02),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    )
                                ],
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: (_selectedMode == 'generate' ? AppTheme.errorRed : AppTheme.primarySkyBlue).withOpacity(0.1),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            loc.translate(_selectedMode == 'generate' 
                                                ? 'Raw Prompt / Rough Thought 🤬' 
                                                : 'Your Email Draft 📝'),
                                            style: theme.textTheme.bodyMedium?.copyWith(
                                              color: _selectedMode == 'generate' ? AppTheme.errorRed : AppTheme.primarySkyBlue,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                        if (_inputController.text.isNotEmpty)
                                          IconButton(
                                            icon: const Icon(Icons.clear_rounded, size: 18),
                                            onPressed: () {
                                              setState(() {
                                                _inputController.clear();
                                                _generatedMailsList.clear();
                                                _editingDraftId = null;
                                              });
                                            },
                                          )
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    TextField(
                                      controller: _inputController,
                                      maxLines: 4,
                                      enabled: !isLoading,
                                      style: const TextStyle(fontSize: 14, height: 1.4),
                                      decoration: InputDecoration(
                                        hintText: loc.translate(_selectedMode == 'generate'
                                            ? "e.g. tell boss I cannot work today because of fever, or decline extra work..."
                                            : "Paste your draft email here to correct spelling, grammar, and enhance its style..."),
                                        fillColor: Colors.transparent,
                                        contentPadding: EdgeInsets.zero,
                                        border: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),

                            // Premium Gradient Refine Button
                            Container(
                              width: double.infinity,
                              height: 54,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                gradient: LinearGradient(
                                  colors: isLoading 
                                      ? [Colors.grey, Colors.grey]
                                      : [AppTheme.primarySkyBlue, const Color(0xFF0284C7)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                boxShadow: [
                                  if (!isLoading)
                                    BoxShadow(
                                      color: AppTheme.primarySkyBlue.withOpacity(0.3),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    )
                                ],
                              ),
                              child: ElevatedButton.icon(
                                onPressed: isLoading ? null : _refine,
                                icon: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 18),
                                label: Text(
                                  loc.translate('Generate Refined Emails'),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  foregroundColor: Colors.white,
                                  shadowColor: Colors.transparent,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 28),

                            // Generated Mails list
                            if (isLoading)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 40.0),
                                child: Center(
                                  child: Column(
                                    children: [
                                      const CircularProgressIndicator(
                                        valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primarySkyBlue),
                                      ),
                                      const SizedBox(height: 16),
                                      Text(
                                        loc.translate('Drafting corporate email options...'),
                                        style: TextStyle(
                                          color: isDark ? Colors.white70 : Colors.grey[600], 
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            else if (_generatedMailsList.isNotEmpty) ...[
                              Row(
                                children: [
                                  Text(
                                    loc.translate('Generated Email Templates'),
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppTheme.primarySkyBlue.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '${_generatedMailsList.length} OPTIONS',
                                      style: const TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.primarySkyBlue,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              ..._generatedMailsList.map((entry) {
                                final tone = entry.key;
                                final mailText = entry.value;
                                final tagColor = _getTagColor(tone);

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 20),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: isDark ? Colors.white10 : Colors.grey[200]!,
                                      width: 1.5,
                                    ),
                                    boxShadow: [
                                      if (!isDark)
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.02),
                                          blurRadius: 8,
                                          offset: const Offset(0, 4),
                                        )
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Colored Accent Left Strip / Tone Indicator Header
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                        decoration: BoxDecoration(
                                          color: tagColor.withOpacity(0.06),
                                          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
                                          border: Border(
                                            bottom: BorderSide(color: isDark ? Colors.white10 : Colors.grey[100]!, width: 1),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: BoxDecoration(
                                                color: tagColor,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              tone.toUpperCase(),
                                              style: TextStyle(
                                                color: tagColor,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 11,
                                                letterSpacing: 0.5,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      
                                      // Render email text in a readable form
                                      Padding(
                                        padding: const EdgeInsets.all(16.0),
                                        child: Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(14),
                                          decoration: BoxDecoration(
                                            color: isDark ? const Color(0xFF161616) : const Color(0xFFF8F9FA),
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(
                                              color: isDark ? Colors.white12 : Colors.grey[100]!,
                                              width: 1,
                                            ),
                                          ),
                                          child: Text(
                                            mailText,
                                            style: TextStyle(
                                              fontSize: 13,
                                              height: 1.6,
                                              fontFamily: 'monospace',
                                              color: isDark ? Colors.white70 : Colors.black87,
                                            ),
                                          ),
                                        ),
                                      ),

                                      // Copy/Save actions
                                      Padding(
                                        padding: const EdgeInsets.only(left: 16, right: 16, bottom: 16),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: OutlinedButton.icon(
                                                onPressed: () => _copyToClipboard(mailText),
                                                icon: const Icon(Icons.copy_rounded, size: 14),
                                                label: Text(loc.translate('Copy Email'), style: const TextStyle(fontSize: 12)),
                                                style: OutlinedButton.styleFrom(
                                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius: BorderRadius.circular(12),
                                                  ),
                                                  side: BorderSide(
                                                    color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                                                  ),
                                                  foregroundColor: isDark ? Colors.white70 : Colors.black87,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: ElevatedButton.icon(
                                                onPressed: () => _saveMailDraft(mailText, tone),
                                                icon: const Icon(Icons.bookmark_rounded, size: 14),
                                                label: Text(loc.translate('Save Draft'), style: const TextStyle(fontSize: 12)),
                                                style: ElevatedButton.styleFrom(
                                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius: BorderRadius.circular(12),
                                                  ),
                                                  backgroundColor: AppTheme.secondaryLightGreen,
                                                  foregroundColor: Colors.white,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                              
                              const SizedBox(height: 12),
                              // Generate More Tones Button
                              Container(
                                width: double.infinity,
                                height: 50,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: AppTheme.secondaryLightGreen.withOpacity(0.5),
                                    width: 1.5,
                                  ),
                                ),
                                child: TextButton.icon(
                                  onPressed: isLoading ? null : _generateMore,
                                  icon: const Icon(Icons.auto_awesome_motion_rounded, color: AppTheme.secondaryLightGreen, size: 16),
                                  label: Text(
                                    loc.translate('Generate More Tones 🪄'),
                                    style: const TextStyle(
                                      color: AppTheme.secondaryLightGreen,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppTheme.secondaryLightGreen,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 40),
                            ],
                          ],
                        ),
                      );
                    },
                  ),

                  // Tab 2: Drafts List Redesigned
                  BlocBuilder<SmartMailBloc, SmartMailState>(
                    builder: (context, state) {
                      if (state is SmartMailLoading) {
                        return ShimmerLoader.listSkeleton();
                      }
                      if (state is SmartMailDraftsLoaded) {
                        final drafts = state.drafts;
                        if (drafts.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.drafts_outlined, size: 64, color: isDark ? Colors.white24 : Colors.grey[300]),
                                const SizedBox(height: 16),
                                Text(
                                  loc.translate('No saved drafts found.'),
                                  style: TextStyle(
                                    color: isDark ? Colors.white60 : Colors.grey[500],
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }
                        return ListView.builder(
                          physics: const BouncingScrollPhysics(),
                          itemCount: drafts.length,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          itemBuilder: (context, idx) {
                            final draft = drafts[idx];
                            final tagColor = _getTagColor(draft.tone);

                            return Container(
                              margin: const EdgeInsets.only(bottom: 16),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isDark ? Colors.white10 : Colors.grey[200]!,
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  if (!isDark)
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.01),
                                      blurRadius: 8,
                                      offset: const Offset(0, 4),
                                    )
                                ],
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Tone Badge & Date
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: tagColor.withOpacity(0.1),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            draft.tone.toUpperCase(),
                                            style: TextStyle(
                                              color: tagColor,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ),
                                        const Spacer(),
                                        Text(
                                          DateFormat.yMMMd().format(draft.updatedAt),
                                          style: const TextStyle(fontSize: 10, color: AppTheme.textSecondary),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    // Refined Email Content preview
                                    Text(
                                      draft.refinedText,
                                      maxLines: 4,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        height: 1.5,
                                        color: isDark ? Colors.white70 : Colors.black87,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    // Actions row
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        // Copy
                                        IconButton(
                                          icon: const Icon(Icons.copy_rounded, size: 18),
                                          onPressed: () => _copyToClipboard(draft.refinedText),
                                          tooltip: loc.translate('Copy Email'),
                                          color: isDark ? Colors.white60 : Colors.grey[600],
                                        ),
                                        const SizedBox(width: 8),
                                        // Edit
                                        IconButton(
                                          icon: const Icon(Icons.edit_rounded, size: 18),
                                          onPressed: () {
                                            setState(() {
                                              _inputController.text = draft.originalText;
                                              // Add current draft to UI state list
                                              _generatedMailsList.clear();
                                              _generatedMailsList.add(MapEntry(draft.tone, draft.refinedText));
                                              _editingDraftId = draft.id;
                                            });
                                            _tabController.animateTo(0);
                                          },
                                          tooltip: loc.translate('Edit'),
                                          color: AppTheme.primarySkyBlue,
                                        ),
                                        const SizedBox(width: 8),
                                        // Delete
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline_rounded, size: 18),
                                          onPressed: () {
                                            context.read<SmartMailBloc>().add(SmartMailDeleteDraftRequested(draft.id));
                                          },
                                          tooltip: loc.translate('Delete'),
                                          color: AppTheme.errorRed,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      }
                      return Center(
                        child: Text(
                          loc.translate('Loading drafts...'),
                          style: TextStyle(color: isDark ? Colors.white60 : Colors.black54),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
