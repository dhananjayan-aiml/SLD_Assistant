import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../services/gemma_service.dart';
import '../utils/app_theme.dart';

class GemmaSetupScreen extends StatefulWidget {
  const GemmaSetupScreen({super.key});

  @override
  State<GemmaSetupScreen> createState() => _GemmaSetupScreenState();
}

class _GemmaSetupScreenState extends State<GemmaSetupScreen> {
  String _status = 'Checking local model...';
  Map<String, dynamic>? _modelInfo;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
  }

  Future<void> _refreshStatus() async {
    setState(() {
      _isBusy = true;
      _status = 'Checking local model...';
    });

    final gemmaService = GemmaService();
    final exists = await gemmaService.checkModelExists();
    final loaded = exists ? await gemmaService.initModel() : false;
    final modelInfo = loaded ? await gemmaService.getManagedModelInfo() : null;

    if (!mounted) return;

    setState(() {
      _modelInfo = modelInfo;
      _status = loaded
          ? 'Model loaded and ready'
          : exists
          ? 'Model found, loading not ready yet'
          : 'No local model loaded';
      _isBusy = false;
    });
  }

  Future<void> _pickAndImportModel() async {
    setState(() {
      _isBusy = true;
      _status = 'Waiting for model file...';
    });

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: false,
        withData: false,
      );

      final pickedPath = result?.files.single.path;
      if (pickedPath == null || pickedPath.isEmpty) {
        if (!mounted) return;
        setState(() {
          _isBusy = false;
          _status = 'No file selected';
        });
        return;
      }

      await GemmaService().importModelFromPath(pickedPath);
      if (!mounted) return;

      setState(() {
        _status = 'Model imported. Verifying load...';
      });
      await _refreshStatus();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _status = 'Import failed. Pick the model file again.';
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Import failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final modelReady = GemmaService().isLoaded;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Model settings'),
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF7FAFF), Color(0xFFFDFDFE)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: const Color(0xFFE6ECF5)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 22,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: AppTheme.accentBlue.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Icon(
                              Icons.auto_awesome_rounded,
                              color: modelReady
                                  ? AppTheme.accentGreen
                                  : AppTheme.accentBlue,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Local model',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelLarge
                                      ?.copyWith(
                                        color: AppTheme.darkText.withValues(
                                          alpha: 0.66,
                                        ),
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.6,
                                      ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  modelReady
                                      ? 'Ready for screening'
                                      : 'Load a Gemma 3n file',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF6F8FC),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0xFFE6ECF5)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: modelReady
                                    ? AppTheme.accentGreen
                                    : AppTheme.accentGold,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _status,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      color: AppTheme.darkText,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_modelInfo != null) ...[
                        const SizedBox(height: 14),
                        Text(
                          'Loaded file: ${_modelInfo!['fileName']}',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                      if (_isBusy) ...[
                        const SizedBox(height: 16),
                        const LinearProgressIndicator(minHeight: 3),
                      ],
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        onPressed: _isBusy ? null : _pickAndImportModel,
                        icon: const Icon(Icons.folder_open_rounded),
                        label: const Text('Pick model file'),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _isBusy ? null : _refreshStatus,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Refresh status'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
