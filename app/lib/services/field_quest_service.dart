import 'package:shared_preferences/shared_preferences.dart';

/// A real-world mission the learner checks off after doing it (feature 10).
class FieldQuest {
  final String id;
  final String titleEs;
  final String titleEn;
  final String titleAr;

  const FieldQuest({
    required this.id,
    required this.titleEs,
    required this.titleEn,
    required this.titleAr,
  });
}

class FieldQuestService {
  static final FieldQuestService instance = FieldQuestService._();
  FieldQuestService._();

  static const String _key = 'field_quests_done';

  static const List<FieldQuest> quests = [
    FieldQuest(
      id: 'padaria',
      titleEs: 'Pide en la panadería sin usar inglés',
      titleEn: 'Order at a bakery using zero English',
      titleAr: 'اطلب في المخبز دون استخدام الإنجليزية',
    ),
    FieldQuest(
      id: 'directions',
      titleEs: 'Pide direcciones en la calle en español',
      titleEn: 'Ask for directions in Spanish',
      titleAr: 'اطلب الاتجاهات بالإسبانية',
    ),
    FieldQuest(
      id: 'pix',
      titleEs: 'Paga con Bizum y pide el comprobante',
      titleEn: 'Pay digitally and ask for the receipt',
      titleAr: 'ادفع عبر بيكس واطلب الإيصال',
    ),
    FieldQuest(
      id: 'bill',
      titleEs: 'Pide la cuenta y revisa el total',
      titleEn: 'Ask for the bill and check the total',
      titleAr: 'اطلب الفاتورة وتحقق من المجموع',
    ),
    FieldQuest(
      id: 'compliment',
      titleEs: 'Haz un cumplido sincero en español',
      titleEn: 'Give a genuine compliment in Spanish',
      titleAr: 'أطرِ شخصاً بصدق بالبرتغالية',
    ),
    FieldQuest(
      id: 'voice_note',
      titleEs: 'Envía un audio en español por WhatsApp',
      titleEn: 'Send a voice note in Spanish on WhatsApp',
      titleAr: 'أرسل رسالة صوتية بالبرتغالية على واتساب',
    ),
  ];

  Future<Set<String>> done() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_key) ?? const []).toSet();
  }

  Future<bool> toggle(String id) async {
    if (!quests.any((q) => q.id == id)) return false;
    final prefs = await SharedPreferences.getInstance();
    final current = (prefs.getStringList(_key) ?? const []).toSet();
    final nowDone = !current.contains(id);
    if (nowDone) {
      current.add(id);
    } else {
      current.remove(id);
    }
    await prefs.setStringList(_key, current.toList());
    return nowDone;
  }
}
