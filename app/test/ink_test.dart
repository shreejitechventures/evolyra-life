import 'package:evolyra_life/core/ink.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
  test('Notebook ink round-trips normalized strokes and rejects malformed data',(){
    final page=InkPage([InkStroke(1,[[.2,.3],[.6,.7]])]);
    final decoded=InkPage.decode(page.encode());
    expect(decoded.strokes.single.color,1);
    expect(decoded.strokes.single.points,[[.2,.3],[.6,.7]]);
    expect(()=>InkPage.decode('{"v":1,"strokes":[{"color":9,"points":[[0,0]]}]}'),throwsFormatException);
    expect(()=>InkPage.decode('{"v":1,"strokes":[{"color":0,"points":[[2,0]]}]}'),throwsFormatException);
  });
}
