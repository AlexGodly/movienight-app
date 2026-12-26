import 'package:flutter/cupertino.dart';

import 'collection_page.dart';
import 'log_screen.dart';
import 'profile_screen.dart';

void openProfile(BuildContext context, String uid) => Navigator.of(context).push(CupertinoPageRoute(builder: (_) => ProfilePage(uid: uid)));
void openCollection(BuildContext context, String cid) => Navigator.of(context).push(CupertinoPageRoute(builder: (_) => CollectionPage(cid: cid)));
void openLog(BuildContext context) => Navigator.of(context).push(CupertinoPageRoute(builder: (_) => const LogScreen()));
