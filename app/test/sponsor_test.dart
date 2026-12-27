import 'package:flutter_test/flutter_test.dart';
import 'package:evolyra_life/core/sponsor.dart';
import 'package:evolyra_life/core/models.dart';

void main(){
  SponsorCreative? creative(DateTime now,{String url='https://example.com/sponsor'})=>SponsorCreative.create(
    name:'Approved sponsor',message:'Sponsored message',url:url,starts:'2027-01-01T00:00:00Z',ends:'2027-02-01T00:00:00Z',now:now);
  test('no default ad and only approved in-window static creative',(){
    expect(SponsorCreative.fromBuild(),isNull);
    expect(creative(DateTime.utc(2026,12,31)),isNull);
    expect(creative(DateTime.utc(2027,1,1))?.name,'Approved sponsor');
    expect(creative(DateTime.utc(2027,2,1)),isNull);
  });
  test('reject insecure URL and tracking query; persist opt out',(){
    for(final url in ['http://example.com','https://example.com/?tracking=1','https://user@example.com','javascript:alert(1)']){
      expect(creative(DateTime.utc(2027,1,2),url:url),isNull);
    }
    expect(creative(DateTime.utc(2027,1,2),url:'')?.destination,isNull);
    final prefs=const Preferences().copyWith(sponsorsEnabled:false);
    expect(Preferences.fromMap(prefs.toMap()).sponsorsEnabled,isFalse);
    expect(Preferences.fromMap({}).sponsorsEnabled,isTrue);
  });
}
