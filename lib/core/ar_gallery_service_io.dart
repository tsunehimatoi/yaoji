import 'package:gal/gal.dart';

Future<void> saveArPhotoToGallery(String path) async {
  var allowed = await Gal.hasAccess();
  if (!allowed) {
    await Gal.requestAccess();
    allowed = await Gal.hasAccess();
  }
  if (!allowed) {
    throw StateError('相册权限未开启');
  }
  await Gal.putImage(path);
}
