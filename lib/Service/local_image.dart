import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

/// Preview of a picked image. In a browser the picker's path is a blob URL,
/// which `FileImage` cannot read.
ImageProvider localImage(File file) =>
    kIsWeb ? NetworkImage(file.path) : FileImage(file) as ImageProvider;
