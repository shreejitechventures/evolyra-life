class Words {
  const Words(this.language);
  final String language;
  String call(String key) {
    final localized = language == 'gu' ? _gu : language == 'hi' ? _hi : _en;
    return localized[key] ?? _en[key] ?? key;
  }

  static const _en = {
    'calendar':'Calendar', 'day':'Day', 'week':'Week', 'month':'Month', 'year':'Year', 'timeline':'Timeline', 'previous':'Previous', 'next':'Next', 'anytime':'Anytime', 'search':'Search tasks', 'duration':'Duration', 'minutes':'min', 'reminders':'Reminders', 'inAppReminder':'In-app reminder', 'none':'None', 'recurrence':'Repeat', 'daily':'Daily', 'weekdays':'Weekdays', 'weekly':'Weekly', 'monthly':'Monthly', 'urgent':'Urgent', 'important':'Important', 'subtasks':'Subtasks', 'add':'Add',
    'today':'Today', 'tasks':'Tasks', 'settings':'Settings', 'personal':'Personal',
    'business':'Business', 'student':'Student', 'family':'Family', 'welcome':'Make today count.',
    'todayPlan':'Your plan', 'topPriorities':'Top priorities', 'completed':'Completed',
    'remaining':'Open tasks', 'newTask':'New task', 'editTask':'Edit task', 'noTasks':'No tasks yet.',
    'addFirst':'Add a task to start planning.', 'upcoming':'All tasks', 'title':'Task name',
    'notes':'Notes', 'date':'Date', 'priority':'Priority', 'normal':'Normal', 'high':'High',
    'top':'Top priority', 'save':'Save', 'cancel':'Cancel', 'delete':'Delete',
    'deleteQuestion':'Delete this task?', 'workspace':'Workspace', 'language':'Language',
    'theme':'Appearance', 'system':'System', 'light':'Light', 'dark':'Dark',
    'privacy':'Privacy & data', 'privacyInfo':'Your planner is stored on this device. No Evolyra server receives it.',
    'syncInfo':'Personal cloud backup will be opt-in. Use local planning without signing in.',
    'localMode':'Local only', 'error':'Unable to save. Try again.', 'retry':'Retry',
    'filterAll':'All', 'filterOpen':'Open', 'filterDone':'Done',
  };
  static const _gu = {
    'calendar':'કૅલેન્ડર', 'day':'દિવસ', 'week':'અઠવાડિયું', 'month':'મહિનો', 'year':'વર્ષ', 'timeline':'સમયરેખા', 'previous':'પાછળ', 'next':'આગળ', 'anytime':'કોઈપણ સમયે', 'search':'કાર્ય શોધો', 'duration':'અવધિ', 'minutes':'મિનિટ', 'reminders':'યાદદાસ્ત', 'inAppReminder':'એપમાં યાદ અપાવો', 'none':'કંઈ નહીં', 'recurrence':'પુનરાવર્તન', 'daily':'દૈનિક', 'weekdays':'કાર્યદિવસો', 'weekly':'સાપ્તાહિક', 'monthly':'માસિક', 'urgent':'તાત્કાલિક', 'important':'મહત્વપૂર્ણ', 'subtasks':'ઉપકાર્યો', 'add':'ઉમેરો',
    'today':'આજે', 'tasks':'કાર્યો', 'settings':'સેટિંગ્સ', 'personal':'વ્યક્તિગત',
    'business':'વ્યવસાય', 'student':'વિદ્યાર્થી', 'family':'પરિવાર', 'welcome':'આજનો દિવસ સાર્થક બનાવો.',
    'todayPlan':'તમારું આયોજન', 'topPriorities':'મુખ્ય પ્રાથમિકતાઓ', 'completed':'પૂર્ણ',
    'remaining':'બાકી કાર્યો', 'newTask':'નવું કાર્ય', 'editTask':'કાર્ય સંપાદિત કરો', 'noTasks':'હજુ કોઈ કાર્ય નથી.',
    'addFirst':'આયોજન શરૂ કરવા કાર્ય ઉમેરો.', 'upcoming':'બધાં કાર્યો', 'title':'કાર્યનું નામ',
    'notes':'નોંધ', 'date':'તારીખ', 'priority':'પ્રાથમિકતા', 'normal':'સામાન્ય', 'high':'ઉચ્ચ',
    'top':'મુખ્ય પ્રાથમિકતા', 'save':'સાચવો', 'cancel':'રદ કરો', 'delete':'કાઢી નાખો',
    'deleteQuestion':'આ કાર્ય કાઢી નાખવું છે?', 'workspace':'કાર્યક્ષેત્ર', 'language':'ભાષા',
    'theme':'દેખાવ', 'system':'સિસ્ટમ', 'light':'લાઇટ', 'dark':'ડાર્ક',
    'privacy':'ગોપનીયતા અને ડેટા', 'privacyInfo':'તમારું આયોજન આ ઉપકરણ પર સંગ્રહાય છે. Evolyra સર્વર તેને મેળવતું નથી.',
    'syncInfo':'વ્યક્તિગત ક્લાઉડ બેકઅપ વૈકલ્પિક રહેશે. સાઇન ઇન વગર સ્થાનિક આયોજન કરો.',
    'localMode':'ફક્ત સ્થાનિક', 'error':'સાચવી શકાયું નથી. ફરી પ્રયાસ કરો.', 'retry':'ફરી પ્રયાસ કરો',
    'filterAll':'બધાં', 'filterOpen':'બાકી', 'filterDone':'પૂર્ણ',
  };
  static const _hi = {
    'calendar':'कैलेंडर', 'day':'दिन', 'week':'सप्ताह', 'month':'महीना', 'year':'वर्ष', 'timeline':'समयरेखा', 'previous':'पिछला', 'next':'अगला', 'anytime':'कभी भी', 'search':'कार्य खोजें', 'duration':'अवधि', 'minutes':'मिनट', 'reminders':'अनुस्मारक', 'inAppReminder':'ऐप में अनुस्मारक', 'none':'कोई नहीं', 'recurrence':'दोहराएं', 'daily':'दैनिक', 'weekdays':'कार्यदिवस', 'weekly':'साप्ताहिक', 'monthly':'मासिक', 'urgent':'अत्यावश्यक', 'important':'महत्वपूर्ण', 'subtasks':'उपकार्य', 'add':'जोड़ें',
    'today':'आज', 'tasks':'कार्य', 'settings':'सेटिंग्स', 'personal':'व्यक्तिगत',
    'business':'व्यवसाय', 'student':'विद्यार्थी', 'family':'परिवार', 'welcome':'आज को सार्थक बनाएं।',
    'todayPlan':'आपकी योजना', 'topPriorities':'मुख्य प्राथमिकताएं', 'completed':'पूर्ण',
    'remaining':'बाकी कार्य', 'newTask':'नया कार्य', 'editTask':'कार्य संपादित करें', 'noTasks':'अभी कोई कार्य नहीं है।',
    'addFirst':'योजना शुरू करने के लिए कार्य जोड़ें।', 'upcoming':'सभी कार्य', 'title':'कार्य का नाम',
    'notes':'नोट्स', 'date':'तारीख', 'priority':'प्राथमिकता', 'normal':'सामान्य', 'high':'उच्च',
    'top':'मुख्य प्राथमिकता', 'save':'सहेजें', 'cancel':'रद्द करें', 'delete':'हटाएं',
    'deleteQuestion':'यह कार्य हटाएं?', 'workspace':'कार्यक्षेत्र', 'language':'भाषा',
    'theme':'दिखावट', 'system':'सिस्टम', 'light':'लाइट', 'dark':'डार्क',
    'privacy':'गोपनीयता और डेटा', 'privacyInfo':'आपकी योजना इस डिवाइस पर सहेजी जाती है। Evolyra सर्वर इसे प्राप्त नहीं करता।',
    'syncInfo':'व्यक्तिगत क्लाउड बैकअप वैकल्पिक होगा। साइन इन किए बिना स्थानीय योजना बनाएं।',
    'localMode':'केवल स्थानीय', 'error':'सहेज नहीं सके। फिर प्रयास करें।', 'retry':'फिर प्रयास करें',
    'filterAll':'सभी', 'filterOpen':'बाकी', 'filterDone':'पूर्ण',
  };
}
