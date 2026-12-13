import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_theme_and_3d.dart';
import '../services/app_database_service.dart';
import '../services/cloud_sync_service.dart';

class LoginScreen extends StatefulWidget {
  final VoidCallback? onLoginSuccess;

  const LoginScreen({
    super.key,
    this.onLoginSuccess,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _formKey = GlobalKey<FormState>();

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  final _secondUserPinCtrl = TextEditingController();
  final _companyCtrl = TextEditingController();
  final _gstinCtrl = TextEditingController();

  bool _isBusy = false;
  bool _obscurePin = true;
  String _selectedRole = 'Primary Admin';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _prefillExistingUser();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _pinCtrl.dispose();
    _secondUserPinCtrl.dispose();
    _companyCtrl.dispose();
    _gstinCtrl.dispose();
    super.dispose();
  }

  String _hashPin(String rawPin) {
    return sha256.convert(utf8.encode(rawPin.trim())).toString();
  }

  Future<void> _prefillExistingUser() async {
    final prefs = await SharedPreferences.getInstance();
    final savedName = prefs.getString('user_name') ?? '';
    final savedPhone = prefs.getString('user_phone') ?? '';
    final savedEmail = prefs.getString('user_email') ?? '';
    final savedCompany = prefs.getString('active_company_name') ?? '';
    final savedGstin = prefs.getString('active_company_gstin') ?? '';
    if (!mounted) return;
    setState(() {
      if (savedName.isNotEmpty) _nameCtrl.text = savedName;
      if (savedPhone.isNotEmpty) _phoneCtrl.text = savedPhone;
      if (savedEmail.isNotEmpty) _emailCtrl.text = savedEmail;
      if (savedCompany.isNotEmpty) _companyCtrl.text = savedCompany;
      if (savedGstin.isNotEmpty) _gstinCtrl.text = savedGstin;
    });
  }

  Future<void> _submitAuth({required bool isSignUp}) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isBusy = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final name = _nameCtrl.text.trim().isEmpty ? 'ATS Billz User' : _nameCtrl.text.trim();
      final phone = _phoneCtrl.text.trim();
      final email = _emailCtrl.text.trim();
      final pin = _pinCtrl.text.trim();
      final pin2 = _secondUserPinCtrl.text.trim();
      final companyName = _companyCtrl.text.trim().isEmpty ? 'My Business' : _companyCtrl.text.trim();
      final gstin = _gstinCtrl.text.trim().toUpperCase();

      if (!isSignUp) {
        final storedHash = prefs.getString('user_pin_hash') ?? '';
        final storedSecondHash = prefs.getString('second_user_pin_hash') ?? '';
        final enteredHash = _hashPin(pin);
        if (storedHash.isNotEmpty && enteredHash != storedHash && (storedSecondHash.isEmpty || enteredHash != storedSecondHash)) {
          if (mounted) showAppSnack(context, 'चुकीचा PIN टाकला आहे. कृपया पुन्हा तपासा.');
          setState(() => _isBusy = false);
          return;
        }
      } else {
        await prefs.setString('user_pin_hash', _hashPin(pin));
        if (pin2.isNotEmpty) {
          await prefs.setString('second_user_pin_hash', _hashPin(pin2));
        }
        await prefs.setString('license_status', prefs.getString('license_status') ?? 'TRIAL');
      }

      await prefs.setBool('is_logged_in', true);
      await prefs.setString('user_name', name);
      await prefs.setString('user_phone', phone);
      await prefs.setString('user_email', email);
      await prefs.setString('user_role', _selectedRole);
      await prefs.setString('active_company_name', companyName);
      await prefs.setString('active_company_gstin', gstin);

      final companies = await AppDatabase.instance.getCompanies();
      RowMap targetCompany;
      if (companies.isNotEmpty) {
        targetCompany = Map<String, dynamic>.from(companies.first)
          ..['name'] = companyName
          ..['gstin'] = gstin
          ..['phone'] = phone
          ..['email'] = email;
      } else {
        targetCompany = <String, dynamic>{
          'name': companyName,
          'gstin': gstin,
          'phone': phone,
          'email': email,
          'state_name': 'Maharashtra',
          'state_code': 27,
          'is_active': 1,
        };
      }

      final companyId = await AppDatabase.instance.insertOrUpdateCompany(targetCompany);
      targetCompany['id'] = companyId;
      await prefs.setInt('active_company_id', companyId);

      try {
        await CloudServerService.instance.pushActivatedCompanyToCloud(targetCompany);
      } catch (_) {}

      if (!mounted) return;
      showAppSnack(context, isSignUp ? 'खाते आणि कंपनी यशस्वी तयार झाली!' : 'लॉगिन यशस्वी झाले!');
      widget.onLoginSuccess?.call();
    } catch (e) {
      if (mounted) showAppSnack(context, 'लॉगिन करताना अडचण आली: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kSkyBg,
      appBar: AppBar(
        backgroundColor: kNavyHeader,
        foregroundColor: Colors.white,
        title: const Text('ATS Billz — Login & Sign Up', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.amberAccent,
          tabs: const [
            Tab(text: 'PIN Login'),
            Tab(text: 'New Sign Up'),
          ],
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: Ats3DCard(
            accent: kNavyPrimary,
            padding: const EdgeInsets.all(14),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'ATS Billz GST Billing & Accounting',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: kNavyHeader),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Primary Admin आणि 2nd User PIN द्वारे जलद लॉगिन व कंपनी सिंक.',
                    style: TextStyle(fontSize: 11.5, color: Colors.black54),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _selectedRole,
                    decoration: const InputDecoration(
                      labelText: 'User Mode',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Primary Admin', child: Text('Primary Admin')),
                      DropdownMenuItem(value: 'Second User (PIN)', child: Text('Second User (PIN)')),
                    ],
                    onChanged: (v) => setState(() => _selectedRole = v ?? 'Primary Admin'),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _companyCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Company / Business Name',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _gstinCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Company GSTIN (Optional)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'User Name',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Mobile Number',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email Address',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _pinCtrl,
                    obscureText: _obscurePin,
                    keyboardType: TextInputType.number,
                    validator: (v) => (v == null || v.trim().length < 4) ? 'किमान 4 अंकी PIN टाका' : null,
                    decoration: InputDecoration(
                      labelText: '4–6 Digit PIN',
                      border: const OutlineInputBorder(),
                      isDense: true,
                      suffixIcon: IconButton(
                        icon: Icon(_obscurePin ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => _obscurePin = !_obscurePin),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _secondUserPinCtrl,
                    obscureText: _obscurePin,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: '2nd User PIN (Optional for Sign Up)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  AnimatedBuilder(
                    animation: _tabController,
                    builder: (context, _) {
                      final isSignUpTab = _tabController.index == 1;
                      return Ats3DButton(
                        label: _isBusy
                            ? 'प्रक्रिया सुरू आहे...'
                            : (isSignUpTab ? 'Create Account & Continue' : 'Login & Continue'),
                        icon: isSignUpTab ? Icons.person_add_alt_1 : Icons.login,
                        color: isSignUpTab ? kTealAccent : kNavyPrimary,
                        expanded: true,
                        onPressed: _isBusy ? null : () => _submitAuth(isSignUp: isSignUpTab),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
