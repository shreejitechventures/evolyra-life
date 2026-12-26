import 'dart:convert';
import 'package:evolyra_life/core/pdf_planner.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
  test('Yearly planner covers all days from the first to last calendar week',(){
    final weeks=weeksOfYear(2027);
    expect(weeks.length,53);
    expect(weeks.first,DateTime(2026,12,28));
    expect(weeks.last,DateTime(2027,12,27));
  });
  test('The linked annual planner and empty task export render valid PDFs',()async{
    final annual=await annualPlanner(2027);
    expect(ascii.decode(annual.take(5).toList()),'%PDF-');
    expect(annual.length,greaterThan(10000));
    final task=await taskPlanPdf(DateTime(2027,1,1),DateTime(2027,1,7),[]);
    expect(ascii.decode(task.take(5).toList()),'%PDF-');
  });
}
