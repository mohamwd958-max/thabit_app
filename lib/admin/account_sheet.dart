import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../theme.dart';
import 'adm.dart';
import 'status.dart';
import 'ui.dart';

const kAdminProfile = '__admin__';

Future<String?> _pickAvatar(BuildContext ctx, String who) async {
  final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 320, maxHeight: 320, imageQuality: 85);
  if (x == null) return null;
  final url = 'data:image/jpeg;base64,${base64Encode(await x.readAsBytes())}';
  try {
    await Adm.rpc('admin_set_avatar', {'p_trainee': who, 'p_url': url});
    return url;
  } catch (e) {
    if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('تعذّر حفظ الصورة: $e')));
    return null;
  }
}

/// "حسابك": my name, picture and description as people see them in the messenger.
Future<void> showAccountSheet(BuildContext context, Map<String, dynamic> prof, VoidCallback onSaved) {
  final name = TextEditingController(text: ss(prof['nickname']));
  final bio = TextEditingController(text: ss(prof['bio']));
  String av = ss(prof['avatar_path']);
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF111111),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => StatefulBuilder(
      builder: (c, set) => Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + MediaQuery.of(c).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('حسابك', style: TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 17)),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: () async {
              final u = await _pickAvatar(c, kAdminProfile);
              if (u != null) { av = u; set(() {}); onSaved(); }
            },
            child: Stack(children: [
              Avatar(ss(name.text).isEmpty ? 'أنا' : name.text, path: av, r: 44),
              Positioned(right: 0, bottom: 0, child: Container(padding: const EdgeInsets.all(5), decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: const Icon(Icons.camera_alt, size: 14, color: Colors.black))),
            ]),
          ),
          const SizedBox(height: 14),
          TextField(controller: name, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(labelText: 'الاسم اللي بيظهر', labelStyle: TextStyle(color: kInk2))),
          const SizedBox(height: 8),
          TextField(controller: bio, maxLines: 3, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(labelText: 'الوصف (يظهر لما حد يدوس على صورتك)', labelStyle: TextStyle(color: kInk2))),
          const SizedBox(height: 14),
          SizedBox(width: double.infinity, child: FilledButton(
            onPressed: () async {
              try {
                await Adm.rpc('admin_save_profile', {'p_trainee': kAdminProfile, 'p_nickname': name.text, 'p_bio': bio.text});
                onSaved();
                if (c.mounted) Navigator.pop(c);
              } catch (e) {
                if (c.mounted) ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text('تعذّر الحفظ: $e')));
              }
            },
            child: const Text('حفظ'),
          )),
        ]),
      ),
    ),
  );
}

/// Tap someone's picture: the big picture with the description under it; tap anywhere to close.
Future<void> showProfileCard(BuildContext context, String name, String avatar, String bio, {VoidCallback? onChange}) {
  return showDialog(
    context: context,
    barrierColor: Colors.black87,
    builder: (c) => GestureDetector(
      onTap: () => Navigator.pop(c),
      child: Material(
        color: Colors.transparent,
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Avatar(name, path: avatar, r: 90),
            const SizedBox(height: 16),
            Text(name, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 20)),
            if (bio.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(32, 10, 32, 0), child: Text(bio, textAlign: TextAlign.center, style: const TextStyle(color: kInk2, fontSize: 15, height: 1.5))),
            if (onChange != null) Padding(padding: const EdgeInsets.only(top: 18), child: TextButton(onPressed: () { Navigator.pop(c); onChange(); }, child: const Text('تغيير الصورة'))),
          ]),
        ),
      ),
    ),
  );
}
