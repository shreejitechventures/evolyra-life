import 'entry.dart';
import 'models.dart';

/// Stable IDs keep dated check-ins in the existing workspace-scoped sync graph.
PlannerEntry diaryRecord(Workspace workspace,EntryKind kind,String category,DateTime date,{
  String? title,String detail='',double value=0,String unit='',String state='active',
}) {
  final day=dayKey(date);
  return PlannerEntry(id:'diary-${workspace.name}-${kind.name}-$category-$day',workspace:workspace,kind:kind,
    title:title??category,day:day,category:category,detail:detail,value:value,unit:unit,state:state);
}
bool annualDate(PlannerEntry entry,DateTime date) =>
  entry.kind==EntryKind.lists && ['birthday','anniversary'].contains(entry.category) &&
  entry.day.substring(5)==dayKey(date).substring(5);

const mealCategories=['breakfast','lunch','dinner','snack'];
const groceryCategories=['produce','dairy','pantry','household','other'];
const listCategories=['books','films','wishlist','travel','birthday','anniversary','other'];
const healthCategories=['sleep','quality','water','activity','cycle'];
