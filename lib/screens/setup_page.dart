import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/setup_models.dart';
import '../services/setup_repository.dart';
import '../services/token_parser.dart';
import '../theme.dart';
import '../widgets/app_shell.dart';
import '../widgets/file_upload_box.dart';
import '../widgets/step_indicator.dart';
import '../widgets/tap_card.dart';

const _supportEmail = 'hola@taploop.com.mx';

Uri _supportEmailUri() {
  return Uri(
    scheme: 'mailto',
    path: _supportEmail,
    queryParameters: const {'subject': 'Ayuda con configuracion de TapLoop'},
  );
}

Future<bool> _launchSupportEmail() {
  return launchUrl(_supportEmailUri());
}

class SetupPage extends StatefulWidget {
  const SetupPage({super.key});

  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  late final SetupRepository repo;
  final Map<String, ProfileDraft> drafts = {};
  final Map<String, GlobalKey<FormState>> formKeys = {};
  final GlobalKey<FormState> sharedFormKey = GlobalKey<FormState>();
  final GlobalKey<FormState> contactFormKey = GlobalKey<FormState>();

  String? token;
  SetupOrder? order;
  bool loading = true;
  bool saving = false;
  String? error;
  int step = 0;

  String companyName = '';
  String? logoUrl;
  String brandPrimaryColor = '#FF5A3D';
  bool useSameProfileForAllCards = false;
  int selectedCardIndex = 0;

  String proposalContactMethod = 'whatsapp';
  String proposalContactEmail = '';
  String proposalContactWhatsapp = '';
  String proposalNotes = '';

  OverlayEntry? _snackOverlay;
  Timer? _snackTimer;

  List<String> get steps => const ['Marca', 'Uso', 'Datos', 'Contacto', 'Revisión', 'Listo'];

  @override
  void initState() {
    super.initState();
    repo = SetupRepository(Supabase.instance.client);
    token = parseSetupToken();
    _load();
  }

  @override
  void dispose() {
    _snackTimer?.cancel();
    _snackOverlay?.remove();
    super.dispose();
  }

  Future<void> _load() async {
    if (token == null || token!.isEmpty) {
      setState(() {
        loading = false;
        error = 'Este enlace no contiene un token válido.';
      });
      return;
    }

    try {
      final loaded = await repo.getOrder(token!);
      setState(() {
        order = loaded;
        companyName = loaded.companyName ?? '';
        logoUrl = loaded.companyLogoUrl;
        brandPrimaryColor = loaded.brandPrimaryColor ?? '#FF5A3D';

        proposalContactMethod = loaded.proposalContactMethod ?? 'whatsapp';
        proposalContactEmail = loaded.proposalContactEmail ?? loaded.customerEmail ?? '';
        proposalContactWhatsapp = loaded.proposalContactWhatsapp ?? loaded.customerPhone ?? '';
        proposalNotes = loaded.proposalNotes ?? '';

        for (final card in loaded.cards) {
          drafts[card.profile.id] = ProfileDraft.fromProfile(card.profile, sourceCardId: card.id);
          formKeys[card.profile.id] = GlobalKey<FormState>();
        }
        if (loaded.isSubmitted) step = 5;
        loading = false;
      });
    } catch (e) {
      setState(() {
        loading = false;
        error = _cleanError(e);
      });
    }
  }

  Future<void> _refresh({bool preserveDrafts = false}) async {
    if (token == null) return;
    final loaded = await repo.getOrder(token!);
    setState(() {
      order = loaded;
      companyName = loaded.companyName ?? companyName;
      logoUrl = loaded.companyLogoUrl ?? logoUrl;
      brandPrimaryColor = loaded.brandPrimaryColor ?? brandPrimaryColor;

      proposalContactMethod = loaded.proposalContactMethod ?? proposalContactMethod;
      proposalContactEmail = loaded.proposalContactEmail ?? proposalContactEmail;
      proposalContactWhatsapp = loaded.proposalContactWhatsapp ?? proposalContactWhatsapp;
      proposalNotes = loaded.proposalNotes ?? proposalNotes;

      for (final card in loaded.cards) {
        if (!preserveDrafts || !drafts.containsKey(card.profile.id)) {
          drafts[card.profile.id] = ProfileDraft.fromProfile(card.profile, sourceCardId: card.id);
        }
        formKeys[card.profile.id] ??= GlobalKey<FormState>();
      }
    });
  }

  Future<void> _saveCompany({bool moveNext = true}) async {
    if (token == null) return;
    setState(() => saving = true);
    try {
      await repo.saveCompany(
        setupToken: token!,
        companyName: companyName.trim().isEmpty ? null : companyName.trim(),
        logoUrl: logoUrl,
        brandPrimaryColor: brandPrimaryColor.trim().isEmpty ? '#FF5A3D' : brandPrimaryColor.trim(),
      );
      await _refresh(preserveDrafts: true);
      if (moveNext) _goToStep(1);
      _snack('Guardado.');
    } catch (e) {
      _snack('No se pudo guardar. ${_cleanError(e)}', danger: true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _uploadLogo(PickedAsset asset) async {
    if (token == null) return;
    setState(() => saving = true);
    try {
      final url = await repo.uploadLogo(setupToken: token!, bytes: asset.bytes, fileName: asset.name);
      setState(() => logoUrl = url);
      await repo.saveCompany(
        setupToken: token!,
        companyName: companyName.trim().isEmpty ? null : companyName.trim(),
        logoUrl: url,
        brandPrimaryColor: brandPrimaryColor,
      );
      _snack('Logo cargado.');
    } catch (e) {
      _snack('No se pudo subir el logo. ${_cleanError(e)}', danger: true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _uploadPhoto(SetupCard card, PickedAsset asset) async {
    if (token == null) return;
    setState(() => saving = true);
    try {
      final url = await repo.uploadProfilePhoto(
        setupToken: token!,
        profileId: card.profile.id,
        bytes: asset.bytes,
        fileName: asset.name,
      );
      setState(() {
        drafts[card.profile.id]?.profilePhotoUrl = url;
        if (useSameProfileForAllCards) {
          for (final c in order!.cards) {
            drafts[c.profile.id]?.profilePhotoUrl = url;
          }
        }
      });
      _snack('Foto cargada.');
    } catch (e) {
      _snack('No se pudo subir la foto. ${_cleanError(e)}', danger: true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _saveProfile(SetupCard card, {bool moveNext = false}) async {
    if (token == null) return;
    final draft = drafts[card.profile.id];
    if (draft == null) return;

    final key = useSameProfileForAllCards ? sharedFormKey : formKeys[card.profile.id];
    if (key?.currentState?.validate() == false) return;
    key?.currentState?.save();

    setState(() => saving = true);
    try {
      if (useSameProfileForAllCards) {
        await _saveSharedDraft(draft);
      } else {
        await repo.saveProfile(
          setupToken: token!,
          profileId: draft.profileId,
          payload: draft.toPayload(logoUrl: logoUrl, primaryColor: brandPrimaryColor),
        );
      }
      await _refresh(preserveDrafts: true);
      _snack('Perfil guardado.');

      if (moveNext) {
        if (useSameProfileForAllCards) {
          _goToStep(3);
        } else {
          final next = selectedCardIndex + 1;
          if (next < (order?.cards.length ?? 0)) {
            setState(() => selectedCardIndex = next);
          } else {
            _goToStep(3);
          }
        }
      }
    } catch (e) {
      _snack('No se pudo guardar el perfil. ${_cleanError(e)}', danger: true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _saveSharedDraft(ProfileDraft sourceDraft) async {
    for (final card in order!.cards) {
      final target = drafts[card.profile.id];
      if (target == null) continue;
      if (target.profileId != sourceDraft.profileId) {
        target.copyValuesFrom(sourceDraft);
      }
      await repo.saveProfile(
        setupToken: token!,
        profileId: target.profileId,
        payload: target.toPayload(logoUrl: logoUrl, primaryColor: brandPrimaryColor),
      );
    }
  }

  Future<void> _saveContact({bool moveNext = true}) async {
    if (token == null) return;
    if (contactFormKey.currentState?.validate() == false) return;
    contactFormKey.currentState?.save();

    setState(() => saving = true);
    try {
      await repo.saveProposalContact(
        setupToken: token!,
        contactMethod: proposalContactMethod,
        contactEmail: proposalContactEmail.trim().isEmpty ? null : proposalContactEmail.trim(),
        contactWhatsapp: proposalContactWhatsapp.trim().isEmpty ? null : proposalContactWhatsapp.trim(),
        notes: proposalNotes.trim().isEmpty ? null : proposalNotes.trim(),
      );
      await _refresh(preserveDrafts: true);
      if (moveNext) _goToStep(4);
      _snack('Contacto guardado.');
    } catch (e) {
      _snack('No se pudo guardar el contacto. ${_cleanError(e)}', danger: true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _submit() async {
    if (order == null || token == null) return;

    final missing = _missingProfiles();
    if (missing.isNotEmpty) {
      _snack('Falta el nombre en ${missing.length} perfil(es).', danger: true);
      setState(() {
        step = 2;
        selectedCardIndex = order!.cards.indexWhere((c) => c.profile.id == missing.first.profile.id).clamp(0, order!.cards.length - 1);
      });
      return;
    }

    if (!_hasValidContact()) {
      _snack('Falta indicar por dónde te contactamos.', danger: true);
      _goToStep(3);
      return;
    }

    final confirmed = await _confirmSubmitDialog();
    if (confirmed != true) return;

    setState(() => saving = true);
    try {
      for (final card in order!.cards) {
        final draft = drafts[card.profile.id]!;
        await repo.saveProfile(
          setupToken: token!,
          profileId: draft.profileId,
          payload: draft.toPayload(logoUrl: logoUrl, primaryColor: brandPrimaryColor),
        );
      }
      await repo.saveProposalContact(
        setupToken: token!,
        contactMethod: proposalContactMethod,
        contactEmail: proposalContactEmail.trim().isEmpty ? null : proposalContactEmail.trim(),
        contactWhatsapp: proposalContactWhatsapp.trim().isEmpty ? null : proposalContactWhatsapp.trim(),
        notes: proposalNotes.trim().isEmpty ? null : proposalNotes.trim(),
      );
      await repo.submitOrder(token!);
      await _refresh();
      _goToStep(5);
      _snack('Datos enviados para propuesta.');
    } catch (e) {
      _snack('No se pudo enviar. ${_cleanError(e)}', danger: true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  bool _hasValidContact() {
    if (proposalContactMethod == 'whatsapp') return proposalContactWhatsapp.trim().isNotEmpty;
    return proposalContactEmail.trim().isNotEmpty;
  }

  List<SetupCard> _missingProfiles() => (order?.cards ?? [])
      .where((c) => drafts[c.profile.id]?.hasRequiredName != true)
      .toList();

  Future<bool?> _confirmSubmitDialog() {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: TapLoopColors.brand.withValues(alpha: 0.16),
      builder: (context) => Dialog(
        elevation: 0,
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: TapLoopColors.line),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.palette_outlined, color: TapLoopColors.brand, size: 40),
                const SizedBox(height: 14),
                Text('¿Enviar datos para propuesta?', style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 8),
                Text('Te contactaremos para mostrarte la propuesta visual antes de continuar.', style: Theme.of(context).textTheme.bodyLarge),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(child: OutlinedButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Editar'))),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: TapLoopColors.brand),
                        onPressed: () => Navigator.of(context).pop(true),
                        child: const Text('Confirmar'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _goToStep(int value) => setState(() => step = value.clamp(0, 5));

  void _snack(String message, {bool danger = false}) {
    final overlay = Overlay.of(context);

    _snackTimer?.cancel();
    _snackOverlay?.remove();

    _snackOverlay = OverlayEntry(
      builder: (context) => _TopRightSnackBar(
        message: message,
        backgroundColor: danger ? TapLoopColors.danger : TapLoopColors.ink,
      ),
    );

    overlay.insert(_snackOverlay!);
    _snackTimer = Timer(const Duration(seconds: 3), () {
      _snackOverlay?.remove();
      _snackOverlay = null;
    });
  }

  String _normalizeHexColor(String input) {
    final cleaned = input.trim().replaceAll('#', '').toUpperCase();
    final short = RegExp(r'^[0-9A-F]{3}$');
    final full = RegExp(r'^[0-9A-F]{6}$');
    if (short.hasMatch(cleaned)) {
      final expanded = cleaned.split('').map((c) => '$c$c').join();
      return '#$expanded';
    }
    if (full.hasMatch(cleaned)) return '#$cleaned';
    return '#FF5A3D';
  }

  Color _hexToColor(String hex) {
    final normalized = _normalizeHexColor(hex).replaceFirst('#', '');
    return Color(int.parse('FF$normalized', radix: 16));
  }

  String _colorToHex(Color color) {
    final rgb = color.toARGB32() & 0x00FFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  Future<void> _pickBrandColor() async {
    var selected = _hexToColor(brandPrimaryColor);
    final applied = await showDialog<Color>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Color principal'),
        content: SingleChildScrollView(
          child: ColorPicker(
            pickerColor: selected,
            onColorChanged: (value) => selected = value,
            enableAlpha: false,
            hexInputBar: true,
            displayThumbColor: true,
            portraitOnly: true,
            labelTypes: const [],
            pickerAreaBorderRadius: const BorderRadius.all(Radius.circular(18)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
          ElevatedButton(onPressed: () => Navigator.of(context).pop(selected), child: const Text('Usar color')),
        ],
      ),
    );

    if (applied == null || !mounted) return;
    setState(() => brandPrimaryColor = _colorToHex(applied));
  }

  Future<void> _openSupportEmail() async {
    if (!await _launchSupportEmail()) {
      if (mounted) _snack('No se pudo abrir tu app de correo.', danger: true);
    }
  }

  String _cleanError(Object e) {
    var text = e.toString();
    text = text.replaceFirst('Exception: ', '');
    text = text.replaceFirst('StorageException(message: ', '');
    text = text.replaceFirst('PostgrestException(message: ', '');
    return text;
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      child: loading
          ? const Center(child: CircularProgressIndicator(color: TapLoopColors.brand))
          : error != null
              ? _ErrorState(message: error!)
              : _content(context),
    );
  }

  Widget _content(BuildContext context) {
    final o = order!;
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 820;

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 18 : 32, vertical: isMobile ? 24 : 38),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _hero(o),
              const SizedBox(height: 26),
              StepIndicator(currentStep: step, steps: steps, onStepTap: (i) => _goToStep(i)),
              const SizedBox(height: 24),
              if (o.isSubmitted) _SubmittedBanner(order: o),
              if (!o.isSubmitted) ...[
                if (step == 0) _brandStep(),
                if (step == 1) _usageStep(),
                if (step == 2) _profilesStep(isMobile),
                if (step == 3) _contactStep(),
                if (step == 4) _reviewStep(),
                if (step == 5) _doneStep(),
              ] else
                _doneStep(),
              const SizedBox(height: 24),
              _supportLine(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hero(SetupOrder o) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Configura tus tarjetas', style: Theme.of(context).textTheme.headlineLarge),
              const SizedBox(height: 10),
              Text(
                'Orden ${o.orderNumber}. Completa tus datos para preparar tu propuesta.',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ],
          ),
        ),
        const SizedBox(width: 18),
        _statusChip('${_completedDrafts()}/${o.cards.length} listos'),
      ],
    );
  }

  Widget _statusChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: TapLoopColors.softOrange,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: TapLoopColors.brand.withValues(alpha: 0.22)),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: TapLoopColors.brand,
              fontWeight: FontWeight.w900,
            ),
      ),
    );
  }

  int _completedDrafts() => drafts.values.where((d) => d.hasRequiredName).length;

  Widget _brandStep() {
    return _plainSection(
      title: 'Marca',
      subtitle: 'Sube el logo y nombre de tu empresa.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            initialValue: companyName,
            decoration: const InputDecoration(labelText: 'Empresa o marca'),
            onChanged: (v) => companyName = v,
          ),
          const SizedBox(height: 16),
          FileUploadBox(
            title: 'Logo principal',
            description: 'PNG, JPG, WEBP o SVG. Máximo 5 MB.',
            currentUrl: logoUrl,
            onPicked: _uploadLogo,
          ),
          const SizedBox(height: 16),
          InkWell(
            onTap: _pickBrandColor,
            borderRadius: BorderRadius.circular(14),
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Color principal',
                helperText: 'Se guarda como hexadecimal.',
              ),
              child: Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: _hexToColor(brandPrimaryColor),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: TapLoopColors.line),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      brandPrimaryColor,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            color: TapLoopColors.text,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  const Icon(Icons.colorize_rounded, color: TapLoopColors.muted),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          _footerNav(
            showBack: false,
            primaryText: 'Continuar',
            onPrimary: saving ? null : _saveCompany,
            secondaryText: 'Guardar',
            onSecondary: saving ? null : () => _saveCompany(moveNext: false),
          ),
        ],
      ),
    );
  }

  Widget _usageStep() {
    final isMobile = MediaQuery.of(context).size.width < 760;
    return _plainSection(
      title: 'Uso de perfiles',
      subtitle: 'Elige cómo capturar los datos.',
      child: Column(
        children: [
          isMobile
              ? Column(children: [_usageOption(true), const SizedBox(height: 12), _usageOption(false)])
              : Row(children: [Expanded(child: _usageOption(true)), const SizedBox(width: 14), Expanded(child: _usageOption(false))]),
          const SizedBox(height: 22),
          _simpleOrderSummary(),
          const SizedBox(height: 24),
          _footerNav(primaryText: 'Continuar', onPrimary: () => _goToStep(2), onBack: () => _goToStep(0)),
        ],
      ),
    );
  }

  Widget _usageOption(bool sameForAll) {
    final selected = useSameProfileForAllCards == sameForAll;
    return InkWell(
      onTap: () => setState(() => useSameProfileForAllCards = sameForAll),
      borderRadius: BorderRadius.circular(18),
      child: TapCard(
        selected: selected,
        child: Row(
          children: [
            Icon(
              selected ? Icons.check_circle : (sameForAll ? Icons.copy_all_rounded : Icons.badge_outlined),
              color: selected ? TapLoopColors.brand : TapLoopColors.ink,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(sameForAll ? 'Mismo perfil' : 'Perfil por tarjeta', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    sameForAll ? 'Una persona, varias tarjetas.' : 'Equipo o datos distintos.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _simpleOrderSummary() {
    final o = order!;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        _typePill('PVC NFC', o.pvcCount, Icons.credit_card_rounded),
        _typePill('Metálicas NFC', o.metalCount, Icons.workspace_premium_rounded),
      ],
    );
  }

  Widget _typePill(String label, int count, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: TapLoopColors.soft, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: TapLoopColors.brand),
          const SizedBox(width: 8),
          Text('$label: $count', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: TapLoopColors.text, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }

  Widget _profilesStep(bool isMobile) {
    final cards = order!.cards;
    final selected = cards[selectedCardIndex.clamp(0, cards.length - 1)];

    if (useSameProfileForAllCards) {
      return _plainSection(
        title: 'Perfil único',
        subtitle: 'Se aplicará a todas tus tarjetas.',
        child: _profileForm(selected, shared: true),
      );
    }

    final selector = _cardList(cards);
    final form = _profileForm(selected);

    return _plainSection(
      title: 'Datos por tarjeta',
      subtitle: 'Selecciona una tarjeta y captura su perfil.',
      child: isMobile
          ? Column(children: [selector, const SizedBox(height: 18), form])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 310, child: selector),
              const SizedBox(width: 22),
              Expanded(child: form),
            ]),
    );
  }

  Widget _cardList(List<SetupCard> cards) {
    return Column(children: [for (var i = 0; i < cards.length; i++) _cardSelector(cards[i], i)]);
  }

  Widget _cardSelector(SetupCard card, int index) {
    final d = drafts[card.profile.id];
    final complete = d?.hasRequiredName == true;
    final selected = index == selectedCardIndex;
    final displayName = d?.displayName.isNotEmpty == true ? d!.displayName : 'Tarjeta ${index + 1}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => setState(() => selectedCardIndex = index),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? TapLoopColors.softOrange : TapLoopColors.soft,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? TapLoopColors.brand.withValues(alpha: 0.35) : Colors.transparent),
          ),
          child: Row(
            children: [
              Icon(complete ? Icons.check_circle : Icons.circle_outlined, color: complete ? TapLoopColors.success : TapLoopColors.muted, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(displayName, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w900, color: TapLoopColors.text)),
                    const SizedBox(height: 4),
                    _cardTypeBadge(card),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cardTypeBadge(SetupCard card) {
    return Text(
      card.isMetal ? 'Metálica NFC' : 'PVC NFC',
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontSize: 12,
            color: card.isMetal ? TapLoopColors.ink : TapLoopColors.brand,
            fontWeight: FontWeight.w900,
          ),
    );
  }

  Widget _profileForm(SetupCard card, {bool shared = false}) {
    final draft = drafts[card.profile.id]!;
    final key = shared ? sharedFormKey : formKeys[card.profile.id]!;

    return Form(
      key: key,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!shared) ...[
            Row(
              children: [
                Expanded(child: Text(card.isMetal ? 'Tarjeta metálica NFC' : 'Tarjeta PVC NFC', style: Theme.of(context).textTheme.titleLarge)),
                _StatusPill(complete: draft.hasRequiredName),
              ],
            ),
            const SizedBox(height: 16),
          ],
          FileUploadBox(
            compact: true,
            avatar: true,
            title: 'Foto de perfil',
            description: 'Opcional. Máximo 5 MB.',
            currentUrl: draft.profilePhotoUrl,
            onPicked: (asset) => _uploadPhoto(card, asset),
          ),
          const SizedBox(height: 18),
          LayoutBuilder(builder: (context, constraints) {
            final two = constraints.maxWidth > 720;
            final fieldWidth = two ? (constraints.maxWidth - 14) / 2 : constraints.maxWidth;
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                _field('Nombre *', draft.firstName, (v) => draft.firstName = v, required: true, width: fieldWidth),
                _field('Apellido', draft.lastName, (v) => draft.lastName = v, width: fieldWidth),
                _field('Puesto', draft.position, (v) => draft.position = v, width: fieldWidth),
                _field('Empresa', draft.company.isEmpty ? companyName : draft.company, (v) => draft.company = v, width: fieldWidth),
                _field('Correo', draft.email, (v) => draft.email = v, width: fieldWidth),
                _field('WhatsApp', draft.phone, (v) => draft.phone = v, width: fieldWidth),
                _field('Sitio web', draft.website, (v) => draft.website = v, width: fieldWidth),
                _field('LinkedIn', draft.linkedinUrl, (v) => draft.linkedinUrl = v, width: fieldWidth),
                _field('Instagram', draft.instagramUrl, (v) => draft.instagramUrl = v, width: fieldWidth),
                _field('Notas', draft.notes, (v) => draft.notes = v, width: constraints.maxWidth, maxLines: 3),
              ],
            );
          }),
          const SizedBox(height: 24),
          _footerNav(
            primaryText: shared ? 'Guardar y continuar' : 'Guardar y continuar',
            onPrimary: saving ? null : () => _saveProfile(card, moveNext: true),
            secondaryText: 'Guardar',
            onSecondary: saving ? null : () => _saveProfile(card),
            onBack: () => _goToStep(1),
          ),
        ],
      ),
    );
  }

  Widget _contactStep() {
    return _plainSection(
      title: 'Contacto',
      subtitle: 'Te enviaremos la propuesta visual antes de continuar.',
      child: Form(
        key: contactFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayoutBuilder(builder: (context, constraints) {
              final isMobile = constraints.maxWidth < 720;
              final whatsapp = _contactOption(
                method: 'whatsapp',
                icon: Icons.chat_bubble_outline_rounded,
                title: 'WhatsApp',
                subtitle: 'Más rápido para revisar ajustes.',
              );
              final email = _contactOption(
                method: 'email',
                icon: Icons.mail_outline_rounded,
                title: 'Correo',
                subtitle: 'Ideal si prefieres tener todo por escrito.',
              );
              return isMobile
                  ? Column(children: [whatsapp, const SizedBox(height: 12), email])
                  : Row(children: [Expanded(child: whatsapp), const SizedBox(width: 14), Expanded(child: email)]);
            }),
            const SizedBox(height: 18),
            if (proposalContactMethod == 'whatsapp')
              TextFormField(
                initialValue: proposalContactWhatsapp,
                decoration: const InputDecoration(labelText: 'Número de WhatsApp'),
                keyboardType: TextInputType.phone,
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Agrega el WhatsApp para contactarte.' : null,
                onChanged: (v) => proposalContactWhatsapp = v,
                onSaved: (v) => proposalContactWhatsapp = v ?? '',
              )
            else
              TextFormField(
                initialValue: proposalContactEmail,
                decoration: const InputDecoration(labelText: 'Correo para recibir propuesta'),
                keyboardType: TextInputType.emailAddress,
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Agrega el correo para contactarte.' : null,
                onChanged: (v) => proposalContactEmail = v,
                onSaved: (v) => proposalContactEmail = v ?? '',
              ),
            const SizedBox(height: 14),
            TextFormField(
              initialValue: proposalNotes,
              decoration: const InputDecoration(
                labelText: 'Comentarios para propuesta',
                hintText: 'Ej. diseño minimalista, usar mi logo en negro, colores de marca...',
              ),
              maxLines: 3,
              onChanged: (v) => proposalNotes = v,
              onSaved: (v) => proposalNotes = v ?? '',
            ),
            const SizedBox(height: 24),
            _footerNav(
              primaryText: 'Continuar',
              onPrimary: saving ? null : _saveContact,
              secondaryText: 'Guardar',
              onSecondary: saving ? null : () => _saveContact(moveNext: false),
              onBack: () => _goToStep(2),
            ),
          ],
        ),
      ),
    );
  }

  Widget _contactOption({
    required String method,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final selected = proposalContactMethod == method;
    return InkWell(
      onTap: () => setState(() => proposalContactMethod = method),
      borderRadius: BorderRadius.circular(18),
      child: TapCard(
        selected: selected,
        child: Row(
          children: [
            Icon(selected ? Icons.check_circle : icon, color: selected ? TapLoopColors.brand : TapLoopColors.ink),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _reviewStep() {
    final cards = order!.cards;
    final missing = _missingProfiles();
    return _plainSection(
      title: 'Revisión',
      subtitle: 'Confirma tus datos antes de enviarlos.',
      child: Column(
        children: [
          for (var i = 0; i < cards.length; i++) _reviewRow(cards[i], i),
          const SizedBox(height: 10),
          _reviewContactRow(),
          if (missing.isNotEmpty) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Faltan ${missing.length} perfil(es) con nombre.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: TapLoopColors.danger, fontWeight: FontWeight.w900),
              ),
            ),
          ],
          const SizedBox(height: 24),
          _footerNav(
            primaryText: 'Enviar datos para propuesta',
            primaryIcon: Icons.palette_outlined,
            primaryOrange: true,
            onPrimary: saving ? null : _submit,
            onBack: () => _goToStep(3),
          ),
        ],
      ),
    );
  }

  Widget _reviewContactRow() {
    final value = proposalContactMethod == 'whatsapp'
        ? proposalContactWhatsapp
        : proposalContactEmail;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: TapLoopColors.softOrange, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          const Icon(Icons.contact_mail_outlined, color: TapLoopColors.brand, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              proposalContactMethod == 'whatsapp' ? 'Contacto por WhatsApp' : 'Contacto por correo',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: TapLoopColors.text, fontWeight: FontWeight.w900),
            ),
          ),
          Flexible(
            child: Text(
              value.trim().isEmpty ? 'Pendiente' : value,
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: TapLoopColors.muted, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _reviewRow(SetupCard card, int index) {
    final d = drafts[card.profile.id];
    final name = d?.displayName ?? '';
    final ok = d?.hasRequiredName == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: TapLoopColors.soft, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Icon(ok ? Icons.check_circle : Icons.error_outline, color: ok ? TapLoopColors.success : TapLoopColors.danger, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              name.isEmpty ? 'Tarjeta ${index + 1} sin nombre' : name,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: TapLoopColors.text, fontWeight: FontWeight.w900),
            ),
          ),
          _cardTypeBadge(card),
        ],
      ),
    );
  }

  Widget _doneStep() {
    return _plainSection(
      title: 'Listo',
      subtitle: 'Recibimos tus datos. Te contactaremos con la propuesta visual.',
      child: const Icon(Icons.check_circle, color: TapLoopColors.success, size: 44),
    );
  }

  Widget _plainSection({required String title, required String subtitle, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 6),
        Text(subtitle, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 24),
        child,
      ],
    );
  }

  Widget _footerNav({
    required String primaryText,
    required VoidCallback? onPrimary,
    VoidCallback? onBack,
    String? secondaryText,
    VoidCallback? onSecondary,
    IconData primaryIcon = Icons.arrow_forward_rounded,
    bool showBack = true,
    bool primaryOrange = false,
  }) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (showBack)
          OutlinedButton.icon(
            onPressed: saving ? null : onBack,
            icon: const Icon(Icons.arrow_back_rounded),
            label: const Text('Regresar'),
          ),
        if (secondaryText != null)
          OutlinedButton(onPressed: saving ? null : onSecondary, child: Text(secondaryText)),
        ElevatedButton.icon(
          style: primaryOrange
              ? ElevatedButton.styleFrom(backgroundColor: TapLoopColors.brand, foregroundColor: Colors.white)
              : null,
          onPressed: onPrimary,
          icon: saving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Icon(primaryIcon),
          label: Text(primaryText),
        ),
      ],
    );
  }

  Widget _supportLine() {
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        children: [
          Text(
            '¿Necesitas ayuda?',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: TapLoopColors.muted,
                  fontWeight: FontWeight.w700,
                ),
          ),
          InkWell(
            onTap: _openSupportEmail,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text(
                _supportEmail,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: TapLoopColors.brand,
                      fontWeight: FontWeight.w900,
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(String label, String initial, ValueChanged<String> onChanged, {bool required = false, double? width, int maxLines = 1}) {
    return SizedBox(
      width: width,
      child: TextFormField(
        initialValue: initial,
        maxLines: maxLines,
        decoration: InputDecoration(labelText: label),
        validator: required ? (v) => (v == null || v.trim().isEmpty) ? 'El nombre es obligatorio.' : null : null,
        onChanged: onChanged,
        onSaved: (v) => onChanged(v ?? ''),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.complete});
  final bool complete;

  @override
  Widget build(BuildContext context) {
    return Text(
      complete ? 'Listo' : 'Pendiente',
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: complete ? TapLoopColors.success : TapLoopColors.muted,
            fontWeight: FontWeight.w900,
          ),
    );
  }
}

class _SubmittedBanner extends StatelessWidget {
  const _SubmittedBanner({required this.order});
  final SetupOrder order;

  @override
  Widget build(BuildContext context) {
    return TapCard(
      highlight: true,
      child: Row(
        children: [
          const Icon(Icons.check_circle, color: TapLoopColors.success),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Esta orden ya fue enviada para propuesta visual.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: TapLoopColors.text,
                    fontWeight: FontWeight.w900,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: TapCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.link_off_rounded, size: 42, color: TapLoopColors.danger),
                const SizedBox(height: 14),
                Text('No pudimos abrir esta configuración', style: Theme.of(context).textTheme.headlineMedium, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(message, style: Theme.of(context).textTheme.bodyLarge, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                InkWell(
                  onTap: () => _launchSupportEmail(),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Text(
                      _supportEmail,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w900,
                            color: TapLoopColors.brand,
                          ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopRightSnackBar extends StatefulWidget {
  const _TopRightSnackBar({required this.message, required this.backgroundColor});
  final String message;
  final Color backgroundColor;

  @override
  State<_TopRightSnackBar> createState() => _TopRightSnackBarState();
}

class _TopRightSnackBarState extends State<_TopRightSnackBar> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 220))..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 640;

    return IgnorePointer(
      child: SafeArea(
        child: Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: const EdgeInsets.only(top: 16, left: 16, right: 16),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isMobile ? width - 32 : 360),
              child: FadeTransition(
                opacity: CurvedAnimation(parent: _controller, curve: Curves.easeOut),
                child: SlideTransition(
                  position: Tween<Offset>(begin: const Offset(0.08, -0.12), end: Offset.zero)
                      .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic)),
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        color: widget.backgroundColor,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x26000000),
                            blurRadius: 24,
                            offset: Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Text(
                        widget.message,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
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
