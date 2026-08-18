import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spreadsheet_decoder/spreadsheet_decoder.dart';

import 'api_service.dart';
import 'firebase_service.dart';
import 'login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final FirebaseService _firebaseService = FirebaseService();
  final ApiService _apiService = ApiService();
  String _selectedLanguage = 'en';
  bool _isImporting = false;
  String _importStatus = '';

  final List<Map<String, String>> _languages = [
    {'name': 'English', 'code': 'en'},
    {'name': 'Tamil', 'code': 'ta'},
    {'name': 'Telugu', 'code': 'te'},
    {'name': 'Hindi', 'code': 'hi'},
    {'name': 'Malayalam', 'code': 'ml'},
    {'name': 'Kannada', 'code': 'kn'},
    {'name': 'Korean', 'code': 'ko'},
    {'name': 'Japanese', 'code': 'ja'},
    {'name': 'Chinese', 'code': 'zh'},
    {'name': 'Spanish', 'code': 'es'},
    {'name': 'French', 'code': 'fr'},
    {'name': 'German', 'code': 'de'},
  ];

  @override
  void initState() {
    super.initState();
    _loadLanguage();
  }

  Future<void> _loadLanguage() async {
    final lang = await _firebaseService.getLanguage();
    if (mounted) setState(() => _selectedLanguage = lang);
  }

  Future<void> _importExcel() async {
    if (_isImporting) return;

    try {
      // 1. Permission Check
      if (Platform.isAndroid) {
        // Request storage permissions. For Android 13+, this requests media permissions internally.
        final status = await Permission.storage.request();
        // Also request manageExternalStorage for broader access if needed on some devices
        final manageStatus = await Permission.manageExternalStorage.request();

        if (!status.isGranted && !manageStatus.isGranted) {
          debugPrint(
            'IMPORT: Permission not fully granted. Attempting anyway as FilePicker might handle it.',
          );
        }
      }

      setState(() {
        _isImporting = true;
        _importStatus = 'Opening file picker...';
      });

      debugPrint('IMPORT: Starting pickFile...');
      final PlatformFile? result = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
      );

      if (result == null) {
        debugPrint('IMPORT: User cancelled picker.');
        if (mounted) setState(() => _isImporting = false);
        return;
      }

      if (mounted) {
        setState(() => _importStatus = 'Reading file content...');
      }

      // 2. Reliable Byte Loading
      Uint8List bytes;
      if (result.path != null) {
        final file = File(result.path!);
        if (await file.exists()) {
          bytes = await file.readAsBytes();
        } else {
          throw 'File not found at path: ${result.path}';
        }
      } else {
        throw 'Could not retrieve file path from device.';
      }

      if (bytes.isEmpty) {
        throw 'The selected file is empty.';
      }

      debugPrint('IMPORT: Bytes loaded: ${bytes.length}');

      if (mounted) {
        setState(() => _importStatus = 'Decoding spreadsheet...');
      }

      // 3. Robust Decoding using SpreadsheetDecoder
      SpreadsheetDecoder? decoder;
      try {
        decoder = SpreadsheetDecoder.decodeBytes(bytes, update: false);
      } catch (e) {
        debugPrint('IMPORT: SpreadsheetDecoder failed: $e');
        throw 'Failed to parse Excel file. Ensure it is a standard .xlsx file.';
      }

      if (decoder.tables.isEmpty) {
        throw 'No data sheets found in the Excel file.';
      }

      // 4. Safe Sheet Identification
      String? activeSheetName;
      for (var key in decoder.tables.keys) {
        activeSheetName = key;
        break;
      }

      if (activeSheetName == null) throw 'No sheets detected.';
      final SpreadsheetTable? sheet = decoder.tables[activeSheetName];
      if (sheet == null)
        throw 'Could not read data from sheet: $activeSheetName';

      int importedCount = 0;
      int skippedCount = 0;
      final totalRowsCount = sheet.rows.length;
      debugPrint('IMPORT: Sheet "$activeSheetName" has $totalRowsCount rows.');

      // 5. Intelligent Row Processing - Updated Schema: Title, Type, TVDB ID, TMDB ID
      for (int i = 1; i < totalRowsCount; i++) {
        final List<dynamic> row = sheet.rows[i];

        if (row.isEmpty) {
          skippedCount++;
          continue;
        }

        String title = 'Unknown';
        String typeRaw = 'movie';
        String idStr = '';
        String platform = 'Other'; // Default if not in schema

        try {
          // Schema based on user image: [0] Title, [1] Type, [2] TVDB ID, [3] TMDB ID
          if (row.length > 0 && row[0] != null) {
            title = row[0].toString().trim();
          }
          if (row.length > 1 && row[1] != null) {
            typeRaw = row[1].toString().toLowerCase();
          }
          // Prioritize TMDB ID (Column 3) for our API
          if (row.length > 3 && row[3] != null) {
            idStr = row[3].toString().trim();
          } else if (row.length > 2 && row[2] != null) {
            // Fallback to TVDB ID if TMDB is missing (though our app primarily uses TMDB)
            idStr = row[2].toString().trim();
          }
        } catch (e) {
          debugPrint('IMPORT: Row $i Parsing Error: $e');
          skippedCount++;
          continue;
        }

        // Mapping to Internal Types
        String type = 'movie';
        if (typeRaw.contains('series') || typeRaw.contains('tv')) {
          type = 'tv';
        }

        if (idStr.isEmpty) {
          skippedCount++;
          continue;
        }

        final id = int.tryParse(idStr);
        if (id == null) {
          debugPrint('IMPORT: Row $i has invalid ID: $idStr');
          skippedCount++;
          continue;
        }

        if (mounted) {
          setState(() {
            _importStatus = 'Vaulting: $title ($i/${totalRowsCount - 1})';
          });
        }

        try {
          // Fetch full TMDB metadata and log session
          final details = await _apiService.fetchDetails(type, id);
          await _firebaseService.logWatchSession(
            id: id,
            type: type,
            platform: platform,
            details: details,
          );
          importedCount++;
        } catch (e) {
          debugPrint('IMPORT ERROR (Row $i): $e');
          skippedCount++;
        }
      }

      if (mounted) {
        setState(() {
          _isImporting = false;
          _importStatus = 'Import Success: $importedCount items added';
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Vault Updated! $importedCount added, $skippedCount skipped.',
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      debugPrint('CRITICAL IMPORT ERROR: $e');
      if (mounted) {
        setState(() {
          _isImporting = false;
          _importStatus = 'Import Failed: $e';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Import Failed: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: FutureBuilder<Map<String, dynamic>?>(
        future: _firebaseService.getUserData(),
        builder: (context, snapshot) {
          final userData = snapshot.data;
          return CustomScrollView(
            slivers: [
              _buildSliverAppBar(userData),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 30, 20, 100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSectionHeader('ACCOUNT SETTINGS'),
                      _buildSettingsCard([
                        _buildSettingsTile(
                          Icons.person_outline,
                          'Name',
                          userData?['name'] ?? 'User',
                        ),
                        _buildSettingsTile(
                          Icons.phone_iphone_rounded,
                          'Mobile',
                          userData?['mobile'] ?? 'N/A',
                        ),
                        _buildSettingsTile(
                          Icons.alternate_email_rounded,
                          'Email',
                          userData?['email'] ?? 'N/A',
                        ),
                      ]),
                      const SizedBox(height: 30),
                      _buildSectionHeader('DATA MANAGEMENT'),
                      _buildSettingsCard([
                        _buildImportTile(),
                        if (_importStatus.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 15),
                            child: Text(
                              _importStatus,
                              style: TextStyle(
                                color: _importStatus.contains('Failed')
                                    ? Colors.redAccent
                                    : Colors.amber,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ]),
                      const SizedBox(height: 30),
                      _buildSectionHeader('PREFERENCES'),
                      _buildSettingsCard([_buildLanguageSelector()]),
                      const SizedBox(height: 30),
                      _buildSectionHeader('APP INFORMATION'),
                      _buildSettingsCard([
                        _buildSettingsTile(
                          Icons.info_outline,
                          'Version',
                          '1.0.0',
                        ),
                      ]),
                      const SizedBox(height: 40),
                      _buildLogoutAction(),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSliverAppBar(Map<String, dynamic>? userData) {
    return SliverAppBar(
      expandedHeight: 280,
      backgroundColor: Colors.black,
      pinned: true,
      iconTheme: const IconThemeData(color: Colors.white),
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          alignment: Alignment.center,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 40),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.amber.withAlpha(100),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.amber.withAlpha(50),
                        blurRadius: 20,
                      ),
                    ],
                  ),
                  child: const CircleAvatar(
                    radius: 50,
                    backgroundColor: Color(0xFF1E1E1E),
                    child: Icon(Icons.person, size: 60, color: Colors.white70),
                  ),
                ),
                const SizedBox(height: 15),
                Text(
                  (userData?['name'] ?? 'USER').toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                  ),
                ),
                Text(
                  userData?['email'] ?? 'access@hub.com',
                  style: const TextStyle(
                    color: Colors.white38,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 5, bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.white24,
          fontSize: 11,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.5,
        ),
      ),
    );
  }

  Widget _buildSettingsCard(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF161616),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withAlpha(10)),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildSettingsTile(
    IconData icon,
    String label,
    String value, {
    bool isAction = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      child: Row(
        children: [
          Icon(icon, color: Colors.amber.withAlpha(200), size: 22),
          const SizedBox(width: 15),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              color: isAction ? Colors.amber : Colors.white24,
              fontSize: 14,
              fontWeight: isAction ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          if (isAction)
            const Icon(
              Icons.chevron_right_rounded,
              color: Colors.amber,
              size: 18,
            ),
        ],
      ),
    );
  }

  Widget _buildImportTile() {
    return InkWell(
      onTap: _isImporting ? null : _importExcel,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Row(
          children: [
            Icon(
              _isImporting ? Icons.sync : Icons.file_upload_outlined,
              color: Colors.amber,
              size: 24,
            ),
            const SizedBox(width: 15),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Import Watch History',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Upload .xlsx format file',
                  style: TextStyle(color: Colors.white38, fontSize: 12),
                ),
              ],
            ),
            const Spacer(),
            if (_isImporting)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.amber,
                ),
              )
            else
              const Icon(Icons.chevron_right_rounded, color: Colors.amber),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
          child: Row(
            children: [
              Icon(
                Icons.translate_rounded,
                color: Colors.amber.withAlpha(200),
                size: 22,
              ),
              const SizedBox(width: 15),
              const Text(
                'Content Language',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 50,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            itemCount: _languages.length,
            separatorBuilder: (context, index) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final lang = _languages[index];
              final isSelected = _selectedLanguage == lang['code'];
              return GestureDetector(
                onTap: () async {
                  setState(() => _selectedLanguage = lang['code']!);
                  await _firebaseService.setLanguage(lang['code']!);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.amber
                        : Colors.white.withAlpha(10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Text(
                      lang['name']!,
                      style: TextStyle(
                        color: isSelected ? Colors.black : Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 15),
      ],
    );
  }

  Widget _buildLogoutAction() {
    return GestureDetector(
      onTap: () async {
        // Clear local UID persistence
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('persisted_uid');
        debugPrint('🧹 Persisted UID cleared from Local Storage');

        await _firebaseService.signOut();
        if (mounted) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const LoginScreen()),
            (route) => false,
          );
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: BoxDecoration(
          color: Colors.redAccent.withAlpha(20),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.redAccent.withAlpha(40)),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.logout_rounded, color: Colors.redAccent, size: 22),
            SizedBox(width: 10),
            Text(
              'LOGOUT ACCOUNT',
              style: TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.5,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
