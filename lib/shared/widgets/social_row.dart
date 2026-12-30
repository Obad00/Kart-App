import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/kart_tokens.dart';
import '../../core/ui/feedback/feedback_overlay.dart';
import '../utils/filled_text.dart';

/// Réseaux reconnus, dans l'ordre d'affichage. Un logo ne s'affiche que pour
/// une adresse de [domains] : un faux site ne peut pas prendre celui d'un
/// réseau.
enum SocialNetwork {
  linkedin('LinkedIn', FontAwesomeIcons.linkedinIn, Color(0xFF0A66C2), ['linkedin.com', 'lnkd.in'], onDark: Color(0xFF3D8FE0)),
  x('X', FontAwesomeIcons.xTwitter, null, ['x.com', 'twitter.com'], profile: 'https://x.com/', handle: r'\w{1,15}'),
  instagram('Instagram', FontAwesomeIcons.instagram, Color(0xFFE4405F), ['instagram.com', 'instagr.am'],
      profile: 'https://www.instagram.com/', handle: r'(?!\.)(?!.*\.\.)[\w.]{1,30}(?<!\.)'),
  tiktok('TikTok', FontAwesomeIcons.tiktok, null, ['tiktok.com'], profile: 'https://www.tiktok.com/@', handle: r'[\w.]{2,24}(?<!\.)'),
  facebook('Facebook', FontAwesomeIcons.facebookF, Color(0xFF1877F2), ['facebook.com', 'fb.com'],
      profile: 'https://www.facebook.com/', handle: r'(?!\.)(?!.*\.\.)[A-Za-z0-9.]{5,50}(?<!\.)'),
  youtube('YouTube', FontAwesomeIcons.youtube, Color(0xFFFF0000), ['youtube.com', 'youtu.be'],
      profile: 'https://www.youtube.com/@', handle: r'(?![._-])[\w.-]{3,30}(?<![._-])'),
  github('GitHub', FontAwesomeIcons.github, null, ['github.com'],
      profile: 'https://github.com/', handle: r'(?=.{1,39}$)[A-Za-z0-9]+(-[A-Za-z0-9]+)*'),

  /// Le seul qui accepte tous les domaines.
  website('Site web', FontAwesomeIcons.globe, Color(0xFF3B82F6), []),
  whatsapp('WhatsApp', FontAwesomeIcons.whatsapp, Color(0xFF25D366), ['wa.me', 'api.whatsapp.com']);

  final String label;
  final FaIconData icon;

  /// Null : logo noir, blanc en thème sombre.
  final Color? color;

  /// Domaines officiels, sous-domaines compris. Vide : tous.
  final List<String> domains;

  /// Même bleu, éclairci : la couleur d'origine se perd sur le rond foncé.
  final Color? onDark;

  /// Début de l'adresse d'un profil, et forme d'un pseudo, si un pseudo suffit
  /// à la retrouver.
  final String? profile;
  final String? handle;

  const SocialNetwork(this.label, this.icon, this.color, this.domains, {this.onDark, this.profile, this.handle});

  Color logoColor(bool dark) => (dark ? onDark : null) ?? color ?? (dark ? Colors.white : Colors.black);

  bool _owns(String host) => domains.isEmpty || domains.any((domain) => _within(host, domain));

  static bool _within(String host, String domain) => host == domain || host.endsWith('.$domain');

  /// Adresse à ouvrir, ou null si [value] n'est ni un lien http(s) de ce
  /// réseau, ni un pseudo valide.
  Uri? link(String? value) {
    final text = filledText(value);
    if (text == null || text.contains(r'\')) return null;
    if (text.contains('://')) {
      // Un pseudo TikTok saisi seul est enregistré « https://awa ».
      final bare = RegExp(r'^https?://([^./?#:]+)/?$').firstMatch(text)?[1];
      return bare == null ? _checked(text) : _fromHandle(bare);
    }
    final host = text.split(RegExp('[/?#]')).first.toLowerCase();
    if (_hostName.hasMatch(host) && _owns(host)) return _checked('https://$text');
    return _fromHandle(text);
  }

  /// Aide affichée sous le champ de saisie.
  String get inputHelp => switch (this) {
        linkedin => 'Le lien de votre profil, ou in/votre-nom',
        website => 'L’adresse de votre site, par exemple votresite.com',
        _ => 'Votre pseudo ou le lien de votre profil',
      };

  /// Ce qui ne va pas dans une saisie, ou null si elle est vide ou valable.
  String? inputProblem(String value) {
    final text = value.trim();
    if (text.isEmpty || link(text) != null) return null;
    if (this == website) return 'Ce lien n’est pas une adresse de site valable.';
    final host = text.split(RegExp('[/?#]')).first.toLowerCase();
    if (text.contains(RegExp('[:/]')) || host.startsWith('www.') || SocialNetwork.values.any((n) => n.domains.any((d) => _within(host, d)))) {
      return 'Ce lien n’est pas un profil $label.';
    }
    return handle == null ? 'Un nom seul ne suffit pas pour retrouver votre profil $label.' : 'Ce pseudo $label n’est pas valable.';
  }

  static final _hostName = RegExp(r'^([a-z0-9-]+\.)+[a-z]{2,}$');

  Uri? _checked(String text) {
    final uri = Uri.tryParse(text);
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https')) || uri.userInfo.isNotEmpty) return null;
    if (!_hostName.hasMatch(uri.host) || !_owns(uri.host)) return null;
    // L'accueil d'un réseau n'est le profil de personne.
    if (domains.isNotEmpty && uri.pathSegments.every((part) => part.isEmpty)) return null;
    return uri;
  }

  Uri? _fromHandle(String text) {
    if (this == linkedin) {
      final match = RegExp(r'^/?in/([\p{L}\p{N}_%-]+)/?$', unicode: true).firstMatch(text);
      return match == null ? null : Uri.tryParse('https://www.linkedin.com/in/${match[1]}');
    }
    if (handle == null) return null;
    final name = text.startsWith('@') ? text.substring(1) : text;
    if (!RegExp('^(?:$handle)\$').hasMatch(name)) return null;
    // « x.com.exemple.test » est une adresse ratée, pas un pseudo.
    final lower = name.toLowerCase();
    if (values.any((n) => n.domains.any((domain) => _within(lower, domain) || lower.startsWith('$domain.')))) return null;
    return Uri.parse('$profile$name');
  }
}

typedef SocialLink = ({SocialNetwork network, Uri uri});

/// Réseaux affichables parmi [values] (clés de l'API : « linkedin », « x »…).
List<SocialLink> socialLinks(Map<dynamic, dynamic> values) => [
      for (final network in SocialNetwork.values)
        if (network.link(values[network.name]?.toString()) case final uri?) (network: network, uri: uri),
    ];

/// Rangée de logos ronds, toujours sur une ligne : elle défile si l'écran est
/// trop étroit. Aucun texte ; le nom du réseau est donné au lecteur d'écran.
class SocialRow extends StatelessWidget {
  static const double size = 44;
  static const double gap = 10;

  final List<SocialLink> links;
  final AlignmentGeometry alignment;

  /// Rond d'un logo, repris par les autres icônes de même rang.
  static ShapeDecoration circle(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ShapeDecoration(
      color: dark ? const Color(0xFF303030) : Colors.white,
      shape: CircleBorder(side: dark ? BorderSide.none : BorderSide(color: KartTokens.light.softBorder)),
    );
  }

  const SocialRow({super.key, required this.links, this.alignment = Alignment.centerLeft});

  Future<void> _open(BuildContext context, SocialLink link) async {
    var opened = false;
    try {
      opened = await launchUrl(link.uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Même message que pour un refus du téléphone.
    }
    if (!opened && context.mounted) {
      FeedbackOverlay.showError(context, title: 'Lien indisponible', subtitle: "Impossible d'ouvrir ${link.network.label}.");
    }
  }

  @override
  Widget build(BuildContext context) {
    if (links.isEmpty) return const SizedBox.shrink();
    final dark = Theme.of(context).brightness == Brightness.dark;
    final circle = SocialRow.circle(context);
    return Align(
      alignment: alignment,
      heightFactor: 1,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        // Le logo suivant dépasse dans la marge : on voit que ça défile.
        clipBehavior: Clip.none,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, link) in links.indexed) ...[
              if (i > 0) const SizedBox(width: gap),
              Semantics(
                button: true,
                label: link.network.label,
                child: SizedBox.square(
                  dimension: size,
                  child: Material(
                    color: circle.color,
                    shape: circle.shape,
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _open(context, link),
                      child: Center(
                        child: ExcludeSemantics(
                          child: FaIcon(link.network.icon, size: 20, color: link.network.logoColor(dark)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
