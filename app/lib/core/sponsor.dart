/// First-party, editorially approved sponsorship creative. No ad SDK,
/// tracking, targeting, background fetching or impression counting.
class SponsorCreative {
  const SponsorCreative._(this.name,this.message,this.destination,this.start,this.end);
  final String name,message;
  final Uri? destination;
  final DateTime start,end;

  static SponsorCreative? fromBuild({DateTime? now}) => create(
    name:const String.fromEnvironment('SPONSOR_NAME'),
    message:const String.fromEnvironment('SPONSOR_MESSAGE'),
    url:const String.fromEnvironment('SPONSOR_URL'),
    starts:const String.fromEnvironment('SPONSOR_START_UTC'),
    ends:const String.fromEnvironment('SPONSOR_END_UTC'),
    now:now??DateTime.now(),
  );

  static SponsorCreative? create({required String name,required String message,required String url,
    required String starts,required String ends,required DateTime now}){
    if(name.trim().isEmpty||name.length>60||message.trim().isEmpty||message.length>180||
        !starts.endsWith('Z')||!ends.endsWith('Z'))return null;
    final start=DateTime.tryParse(starts),end=DateTime.tryParse(ends);
    if(start==null||end==null||!end.isAfter(start)||now.isBefore(start)||!now.isBefore(end))return null;
    final uri=url.isEmpty?null:Uri.tryParse(url);
    if(url.isNotEmpty&&(uri==null||uri.scheme!='https'||uri.host.isEmpty||uri.userInfo.isNotEmpty||
        uri.hasQuery||uri.hasFragment))return null;
    return SponsorCreative._(name.trim(),message.trim(),uri,start,end);
  }
}