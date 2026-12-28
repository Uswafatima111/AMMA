/// Local knowledge base for the AMMA assistant.
///
/// Every entry paraphrases ONE official page (WHO, or the Indian Ministry of
/// Health and Family Welfare / National Health Mission) and links to it.
/// All links were opened and read on [sourcesCheckedOn].
///
/// `reviewStatus` stays `clinical_review_required` until a clinician has
/// approved the wording, and only then should `lastReviewed` be set.
class MaternalKnowledge {
  static const String sourcesCheckedOn = '2026-12-28';

  static const String _safeMotherhoodBooklet =
      'Ministry of Health and Family Welfare: Safe Motherhood Booklet';
  static const String _safeMotherhoodBookletUrl =
      'https://nhm.gov.in/images/pdf/programmes/maternal-health/guidelines/my_safe_motherhood_booklet_english.pdf';

  static const List<Map<String, dynamic>> entries = [
    // ---------------------------------------------------------------- Safety
    {
      'id': 'danger_signs',
      'topic': 'Pregnancy Danger Signs',
      'category': 'safety',
      'keywords': [
        'danger signs',
        'danger signals',
        'warning signs',
        'bleeding',
        'headache',
        'severe headache',
        'blurred vision',
        'vision changes',
        'fits',
        'convulsions',
        'seizure',
        'abdominal pain',
        'chest pain',
        'breathing difficulty',
        'difficulty breathing',
        'shortness of breath',
        'swelling',
        'fever',
        'baby movements',
        'fetal movement',
        'leaking water',
        'burning urine',
      ],
      'content':
          'The Safe Motherhood Booklet lists these danger signals in '
          'pregnancy: bleeding from the vagina, fits, severe or continuous '
          'pain in the abdomen, fever, fainting, breathlessness, swelling all '
          'over the body, blurred vision, high blood pressure, fewer or no '
          'baby movements, burning when passing urine, excessive nausea and '
          'vomiting, and leaking from the vagina before labour. Labour pains '
          'or leaking before the 9th month is also a danger signal. If any of '
          'these happens, seek help immediately; do not wait for an AMMA '
          'response.',
      'source': _safeMotherhoodBooklet,
      'sourceUrl': _safeMotherhoodBookletUrl,
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'labour_danger_signs',
      'topic': 'Danger Signs in Labour',
      'category': 'safety',
      'keywords': [
        'labour',
        'labor',
        'labour pains',
        'labor pains',
        'long labour',
        'water breaking',
        'leaking',
        'contractions',
      ],
      'content':
          'The Safe Motherhood Booklet says to contact a referral hospital '
          'immediately for labour pains lasting more than 12 hours, leaking '
          'for more than 12 hours without labour pains, foul-smelling '
          'leaking, continuous abdominal pain, or labour pains or leaking '
          'before the 9th month. Families should not delay contacting a '
          'health facility when labour starts.',
      'source': _safeMotherhoodBooklet,
      'sourceUrl': _safeMotherhoodBookletUrl,
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'postnatal_danger_signs',
      'topic': 'Danger Signs After Delivery',
      'category': 'safety',
      'keywords': [
        'after delivery',
        'after birth',
        'after childbirth',
        'postpartum',
        'postnatal problems',
        'foul smelling discharge',
        'stitches',
        'tear',
      ],
      'content':
          'After delivery, the Safe Motherhood Booklet says to contact a '
          'referral hospital for excessive vaginal bleeding, difficulty in '
          'breathing, blurred vision and fits, fever, fainting, foul-smelling '
          'vaginal discharge, or being unable to control urine or stools. '
          'Contact the primary health centre for a tear, being unable to pass '
          'urine, burning when passing urine, lower abdominal pain, or '
          'difficulty in breastfeeding.',
      'source': _safeMotherhoodBooklet,
      'sourceUrl': _safeMotherhoodBookletUrl,
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'newborn_danger_signs',
      'topic': 'Newborn Danger Signs',
      'category': 'safety',
      'keywords': [
        'newborn danger signs',
        'baby danger signs',
        'sick baby',
        'baby sick',
        'baby fever',
        'baby not feeding',
        'baby jaundice',
        'jaundice',
        'baby breathing',
        'umbilical cord infection',
      ],
      'content':
          'The Safe Motherhood Booklet says a newborn needs a medical officer '
          'or ANM immediately for difficulty in breathing, being unable to '
          'suck, not passing urine or stools, a red or pus-filled cord stump, '
          'many skin pustules or one large boil, jaundice, fever, diarrhoea, '
          'being dull and lethargic, seizures, red or infected eyes, or any '
          'birth defect.',
      'source': _safeMotherhoodBooklet,
      'sourceUrl': _safeMotherhoodBookletUrl,
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'emergency',
      'topic': 'Emergency Response and Ambulance Numbers',
      'category': 'safety',
      'keywords': [
        'emergency',
        'sos',
        'urgent',
        'critical',
        'ambulance',
        'ambulance number',
        '108',
        '102',
        'hospital transport',
      ],
      'content':
          'The National Health Mission describes 108 as the emergency '
          'response number, mainly for critical care, trauma and accidents, '
          'and 102 as basic patient transport aimed at pregnant women and '
          'children, including free transfer from home to a facility. For a '
          'serious symptom, call for help now and do not wait for an AI '
          'response. AMMA does not call an ambulance for you.',
      'source':
          'National Health Mission: Emergency Response and Patient Transport Service',
      'sourceUrl':
          'https://nhm.gov.in/index1.php?lang=1&level=2&sublinkid=1217&lid=189',
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },

    // ---------------------------------------------------- Clinical information
    {
      'id': 'hypertension',
      'topic': 'Blood Pressure During Pregnancy',
      'category': 'clinical_information',
      'keywords': [
        'blood pressure',
        'high blood pressure',
        'high bp',
        'bp',
        'hypertension',
        'pressure reading',
        'headache',
        'blurred vision',
      ],
      'content':
          'The Safe Motherhood Booklet says blood pressure should be checked '
          'at every antenatal visit, because high blood pressure can be '
          'dangerous for mother and baby, and lists high blood pressure as a '
          'danger signal. AMMA cannot interpret an individual reading. Ask a '
          'healthcare professional to assess it, especially if you also feel '
          'unwell.',
      'source': _safeMotherhoodBooklet,
      'sourceUrl': _safeMotherhoodBookletUrl,
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'pre_eclampsia',
      'topic': 'Pre-eclampsia',
      'category': 'clinical_information',
      'keywords': [
        'pre eclampsia',
        'preeclampsia',
        'eclampsia',
        'protein in urine',
        'swelling of hands and face',
        'swelling',
      ],
      'content':
          'WHO describes pre-eclampsia as high blood pressure with protein in '
          'the urine that appears after 20 weeks of pregnancy. Signs can '
          'include severe headache, vision problems, upper abdominal pain, '
          'nausea and vomiting, and swelling of the hands and face, but some '
          'women have no symptoms, so regular blood pressure and urine checks '
          'matter. It can progress to seizures, which can be '
          'life-threatening. Seek medical care for concerns in pregnancy or '
          'after childbirth.',
      'source': 'World Health Organization: Pre-eclampsia fact sheet',
      'sourceUrl':
          'https://www.who.int/news-room/fact-sheets/detail/pre-eclampsia',
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'anemia',
      'topic': 'Anemia and Hemoglobin',
      'category': 'clinical_information',
      'keywords': [
        'hemoglobin',
        'haemoglobin',
        'hb',
        'anemia',
        'anaemia',
        'low hemoglobin',
        'low haemoglobin',
        'tired',
        'fatigue',
        'weakness',
        'dizziness',
      ],
      'content':
          'WHO lists tiredness, dizziness, cold hands and feet, headache and '
          'shortness of breath as common symptoms of anaemia, and says '
          'pregnant women are among those most at risk. Anaemia in pregnancy '
          'is linked to premature birth and low birth weight. Speak to a '
          'health-care provider early if you have symptoms. AMMA cannot '
          'interpret a hemoglobin result or recommend a dose; discuss it with '
          'your ANM, ASHA or doctor.',
      'source': 'World Health Organization: Anaemia fact sheet',
      'sourceUrl': 'https://www.who.int/news-room/fact-sheets/detail/anaemia',
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'iron_rich_food',
      'topic': 'Iron-Rich Food and Iron Absorption',
      'category': 'wellbeing',
      'keywords': [
        'iron food',
        'iron rich food',
        'foods with iron',
        'increase hemoglobin',
        'increase iron',
        'tea',
        'coffee',
        'vitamin c',
        'iron absorption',
      ],
      'content':
          'WHO suggests iron-rich foods such as legumes, dark green leafy '
          'vegetables, fortified cereals, lean red meat, fish and poultry, '
          'together with foods rich in vitamin C, which help the body absorb '
          'iron. Avoid tea, coffee, cocoa, bran and calcium with iron-rich '
          'meals, and take calcium and iron supplements at different times of '
          'the day.',
      'source': 'World Health Organization: Anaemia fact sheet',
      'sourceUrl': 'https://www.who.int/news-room/fact-sheets/detail/anaemia',
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'iron_calcium_tablets',
      'topic': 'Iron, Folic Acid and Calcium Tablets',
      'category': 'clinical_information',
      'keywords': [
        'iron tablet',
        'iron tablets',
        'iron',
        'ifa',
        'folic acid',
        'calcium',
        'calcium tablet',
        'calcium tablets',
        'supplement',
        'supplements',
      ],
      'content':
          'The National Health Mission antenatal care package includes iron '
          'and folic acid (IFA) and calcium supplements for 6 months during '
          'pregnancy and 6 months after delivery. AMMA cannot recommend a '
          'dose. Take the tablets as your ANM or doctor advises, and ask them '
          'before stopping or changing them.',
      'source': 'National Health Mission: Maternal Health',
      'sourceUrl':
          'https://nhm.gov.in/index1.php?lang=1&level=2&sublinkid=822&lid=218',
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'gestational_diabetes',
      'topic': 'Diabetes in Pregnancy',
      'category': 'clinical_information',
      'keywords': [
        'diabetes',
        'gestational diabetes',
        'gdm',
        'blood sugar',
        'sugar test',
        'high sugar',
      ],
      'content':
          'WHO describes gestational diabetes as raised blood glucose that '
          'occurs during pregnancy. It increases the risk of complications in '
          'pregnancy and at delivery, and the later risk of type 2 diabetes. '
          'It is found through prenatal screening rather than through '
          'symptoms, so ask your ANM or doctor about the test. AMMA cannot '
          'interpret a sugar result.',
      'source': 'World Health Organization: Diabetes fact sheet',
      'sourceUrl': 'https://www.who.int/news-room/fact-sheets/detail/diabetes',
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'preterm_birth',
      'topic': 'Premature Birth',
      'category': 'clinical_information',
      'keywords': [
        'preterm',
        'preterm birth',
        'premature',
        'premature baby',
        'premature birth',
        'early delivery',
        'born early',
      ],
      'content':
          'WHO defines preterm birth as a baby born alive before 37 completed '
          'weeks of pregnancy. Causes include carrying more than one baby, '
          'infections, diabetes and high blood pressure, but often no cause '
          'is found. Skin-to-skin (kangaroo) care right after birth and early '
          'breastfeeding help preterm babies. Labour pains or leaking before '
          'the 9th month need medical help immediately.',
      'source': 'World Health Organization: Preterm birth fact sheet',
      'sourceUrl':
          'https://www.who.int/news-room/fact-sheets/detail/preterm-birth',
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'maternal_mental_health',
      'topic': 'Mental Health in Pregnancy and After Birth',
      'category': 'wellbeing',
      'keywords': [
        'mental health',
        'depression',
        'depressed',
        'sad',
        'sadness',
        'anxiety',
        'anxious',
        'worried',
        'stress',
        'crying',
        'lonely',
        'feeling low',
      ],
      'content':
          'WHO says virtually all women can develop a mental disorder during '
          'pregnancy or in the first year after delivery, most often '
          'depression, and that these conditions are treatable. Extreme '
          'stress, violence and low social support raise the risk. Tell your '
          'ASHA, a doctor or someone you trust how you feel. If you have '
          'thoughts of harming yourself or your baby, get help immediately.',
      'source': 'World Health Organization: Maternal mental health',
      'sourceUrl':
          'https://www.who.int/teams/mental-health-and-substance-use/promotion-prevention/maternal-mental-health',
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },

    // ------------------------------------------------------------ Care access
    {
      'id': 'antenatal_care',
      'topic': 'Antenatal Care Check-ups',
      'category': 'care_access',
      'keywords': [
        'antenatal',
        'prenatal',
        'anc',
        'checkup',
        'check up',
        'how many checkups',
        'how many visits',
        'appointment',
        'routine care',
        'first visit',
        'register pregnancy',
        'tests in pregnancy',
      ],
      'content':
          'The National Health Mission recommends at least four antenatal '
          'visits, with early registration and the first visit in the first '
          'three months. The package includes a physical and abdominal '
          'examination, hemoglobin and urine tests, screening for diabetes, '
          'HIV and syphilis, the Td vaccine, iron-folic acid and calcium, and '
          'counselling on nutrition and family planning.',
      'source': 'National Health Mission: Maternal Health',
      'sourceUrl':
          'https://nhm.gov.in/index1.php?lang=1&level=2&sublinkid=822&lid=218',
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'who_antenatal_contacts',
      'topic': 'WHO Antenatal Contact Schedule',
      'category': 'care_access',
      'keywords': [
        'antenatal schedule',
        'checkup schedule',
        'eight contacts',
        'when is next checkup',
        'which weeks',
        'ultrasound',
        'ultrasound scan',
        'scan',
      ],
      'content':
          'WHO recommends eight antenatal contacts: the first in the first 12 '
          'weeks, then at 20, 26, 30, 34, 36, 38 and 40 weeks, with one '
          'ultrasound before 24 weeks. Your local health centre may follow a '
          'different schedule, so confirm your next visit with your ASHA or '
          'ANM.',
      'source':
          'World Health Organization: New guidelines on antenatal care for a positive pregnancy experience',
      'sourceUrl':
          'https://www.who.int/news/item/07-11-2016-new-guidelines-on-antenatal-care-for-a-positive-pregnancy-experience',
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'birth_preparedness',
      'topic': 'Preparing for Birth',
      'category': 'care_access',
      'keywords': [
        'prepare for birth',
        'prepare for delivery',
        'preparing for delivery',
        'birth plan',
        'hospital bag',
        'where to deliver',
        'home delivery',
        'institutional delivery',
        'blood donor',
        'family support',
      ],
      'content':
          'The Safe Motherhood Booklet advises choosing to deliver in a '
          'health institution, arranging money and transport beforehand, and '
          'identifying a blood donor for emergencies. Carry your Mother and '
          'Child card to every visit and to the place of delivery. Stay in '
          'the facility for at least 48 hours after delivery, because most '
          'complications happen in that time.',
      'source': _safeMotherhoodBooklet,
      'sourceUrl': _safeMotherhoodBookletUrl,
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'postnatal_care',
      'topic': 'Postnatal Care Visits',
      'category': 'care_access',
      'keywords': [
        'postnatal',
        'postnatal care',
        'postnatal visit',
        'checkup after delivery',
        'visits after delivery',
        'home visit',
        'home visits',
        'care after delivery',
      ],
      'content':
          'Under the National Health Mission, an ASHA makes six home visits '
          'after a delivery in a facility, on days 3, 7, 14, 21, 28 and 42. '
          'After a home delivery there are seven visits, with an extra one '
          'within 24 hours of birth. The visits help to find danger signs in '
          'the mother and baby early.',
      'source': 'National Health Mission: Maternal Health',
      'sourceUrl':
          'https://nhm.gov.in/index1.php?lang=1&level=2&sublinkid=822&lid=218',
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'asha_assistance',
      'topic': 'Getting Help from an ASHA',
      'category': 'care_access',
      'keywords': [
        'asha',
        'asha worker',
        'community health worker',
        'who can help',
        'get help',
        'health worker',
        'immunisation help',
        'anc help',
      ],
      'content':
          'The National Health Mission describes the ASHA as the first '
          'contact for the health needs of women and children. She counsels '
          'on birth preparedness, safe delivery, breastfeeding, immunisation '
          'and contraception, helps women reach antenatal and postnatal '
          'check-ups, and makes referrals. AMMA cannot confirm which services '
          'are available in your area.',
      'source':
          'National Health Mission: About Accredited Social Health Activist (ASHA)',
      'sourceUrl':
          'https://nhm.gov.in/images/pdf/programmes/RBSK/Resourc_Documents/index1.php?lang=1&level=1&lid=226&sublinkid=150',
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },

    // -------------------------------------------------------------- Wellbeing
    {
      'id': 'nutrition_wellbeing',
      'topic': 'Food During Pregnancy',
      'category': 'wellbeing',
      'keywords': [
        'nutrition',
        'food',
        'foods',
        'diet',
        'eat',
        'eating',
        'meal',
        'meals',
        'fruit',
        'fruits',
        'vegetables',
        'milk',
        'protein',
        'vegetarian',
        'wellbeing',
        'well being',
      ],
      'content':
          'The Safe Motherhood Booklet advises one extra meal a day during '
          'pregnancy and a varied diet: milk and dairy foods, fresh seasonal '
          'fruit and vegetables, green leafy vegetables, cereals, whole '
          'grains, pulses and nuts, with egg, meat, chicken or fish for those '
          'who eat them. If you have a health condition, ask your ASHA or '
          'doctor which foods suit you.',
      'source': _safeMotherhoodBooklet,
      'sourceUrl': _safeMotherhoodBookletUrl,
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'rest_sleep',
      'topic': 'Rest and Sleep During Pregnancy',
      'category': 'wellbeing',
      'keywords': [
        'rest',
        'sleep',
        'sleeping',
        'sleep position',
        'left side',
        'lifting',
        'heavy weight',
        'heavy work',
        'work during pregnancy',
      ],
      'content':
          'The Safe Motherhood Booklet advises 8 hours of sleep at night and '
          'at least 2 hours of rest during the day, lying on the left side, '
          'and avoiding hard work such as lifting heavy weights. Share some '
          'tasks with others and do not overexert yourself.',
      'source': _safeMotherhoodBooklet,
      'sourceUrl': _safeMotherhoodBookletUrl,
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'physical_activity',
      'topic': 'Physical Activity in Pregnancy',
      'category': 'wellbeing',
      'keywords': [
        'exercise',
        'physical activity',
        'walking',
        'walk',
        'yoga',
        'staying active',
      ],
      'content':
          'WHO says regular physical activity during and after pregnancy is '
          'linked to a lower risk of pre-eclampsia, gestational diabetes, '
          'excessive weight gain, delivery complications and postpartum '
          'depression. Ask your doctor or ANM which activity is safe for you, '
          'especially if your pregnancy is high-risk.',
      'source': 'World Health Organization: Physical activity fact sheet',
      'sourceUrl':
          'https://www.who.int/news-room/fact-sheets/detail/physical-activity',
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'family_planning',
      'topic': 'Family Planning After Birth',
      'category': 'wellbeing',
      'keywords': [
        'family planning',
        'contraception',
        'contraceptive',
        'birth control',
        'spacing',
        'gap between pregnancies',
        'next pregnancy',
        'condom',
        'copper t',
        'iucd',
      ],
      'content':
          'The Safe Motherhood Booklet recommends a gap of two to five years '
          'between pregnancies for the mother\'s health and the baby\'s care. '
          'Methods it lists include condoms, an intrauterine device (IUCD), '
          'injections, pills, and tubectomy or vasectomy when the family is '
          'complete. The right method and when to start depend on you, '
          'including whether you are breastfeeding, so ask your ANM or '
          'doctor.',
      'source': _safeMotherhoodBooklet,
      'sourceUrl': _safeMotherhoodBookletUrl,
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },

    // ----------------------------------------------------------- Baby care
    {
      'id': 'breastfeeding',
      'topic': 'Breastfeeding',
      'category': 'baby_care',
      'keywords': [
        'breastfeeding',
        'breastfeed',
        'breast milk',
        'breast feeding',
        'feeding baby',
        'feed baby',
        'colostrum',
        'first milk',
        'honey',
        'formula',
        'water to baby',
      ],
      'content':
          'WHO recommends starting breastfeeding within one hour of birth and '
          'giving only breast milk for the first 6 months, with no other food '
          'or liquid, not even water. Feed as often as the baby wants, day '
          'and night, and avoid bottles, teats and pacifiers. If feeding is '
          'difficult or painful, ask your ASHA or ANM for help.',
      'source': 'World Health Organization: Breastfeeding',
      'sourceUrl': 'https://www.who.int/health-topics/breastfeeding',
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'complementary_feeding',
      'topic': 'Starting Solid Food for Baby',
      'category': 'baby_care',
      'keywords': [
        'solid food',
        'solid foods',
        'complementary feeding',
        'complementary food',
        'baby food',
        'weaning',
        'six months',
        '6 months',
      ],
      'content':
          'WHO recommends starting complementary foods at 6 months in small '
          'amounts, while continuing to breastfeed up to 2 years or beyond. '
          'Give 2 to 3 meals a day at 6 to 8 months and 3 to 4 meals a day at '
          '9 to 23 months, with 1 to 2 snacks as needed.',
      'source':
          'World Health Organization: Infant and young child feeding fact sheet',
      'sourceUrl':
          'https://www.who.int/news-room/fact-sheets/detail/infant-and-young-child-feeding',
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'newborn_care',
      'topic': 'Newborn Care at Home',
      'category': 'baby_care',
      'keywords': [
        'newborn',
        'newborn care',
        'bathe baby',
        'baby bath',
        'first bath',
        'cord care',
        'umbilical cord',
        'cord stump',
        'keep baby warm',
        'burping',
        'gripe water',
      ],
      'content':
          'The Safe Motherhood Booklet advises drying and wrapping the baby '
          'right after birth, keeping the baby warm with head and feet '
          'covered, giving a bath only after 48 hours, and burping after every '
          'feed. Keep the cord stump clean and dry and apply nothing on it. '
          'Do not give honey or gripe water: give only breast milk for the '
          'first six months.',
      'source': _safeMotherhoodBooklet,
      'sourceUrl': _safeMotherhoodBookletUrl,
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },

    // ------------------------------------------------------------ Vaccination
    {
      'id': 'uip_vaccination',
      'topic': 'Baby Vaccination Schedule',
      'category': 'immunisation',
      'keywords': [
        'uip',
        'vaccine',
        'vaccines',
        'vaccination',
        'immunisation',
        'immunization',
        'baby vaccine',
        'baby vaccines',
        'vaccination schedule',
        'immunisation schedule',
        'polio',
        'bcg',
      ],
      'content':
          'The National Immunization Schedule lists BCG, oral polio and '
          'hepatitis B at birth; oral polio, pentavalent and rotavirus at 6, '
          '10 and 14 weeks; injectable polio at 6 and 14 weeks; '
          'measles-rubella at 9 to 12 months; and boosters at 16 to 24 '
          'months. Some vaccines are given only in certain states or '
          'districts. This is not a personal schedule: check the baby\'s MCP '
          'card and confirm the next dose with your ASHA or ANM.',
      'source': 'National Health Mission: National Immunization Schedule',
      'sourceUrl':
          'https://nhm.gov.in/New_Updates_2018/NHM_Components/Immunization/report/National_%20Immunization_Schedule.pdf',
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'td_vaccine',
      'topic': 'Td (Tetanus) Vaccine in Pregnancy',
      'category': 'immunisation',
      'keywords': [
        'td',
        'tt',
        'tetanus',
        'tetanus injection',
        'tt injection',
        'td vaccine',
        'vaccine in pregnancy',
        'vaccine for pregnant women',
        'injection in pregnancy',
      ],
      'content':
          'The National Immunization Schedule gives pregnant women Td-1 early '
          'in pregnancy and Td-2 four weeks later. One Td booster is given '
          'instead if two TT or Td doses were received in a pregnancy within '
          'the last 3 years. Ask your ANM which doses you need.',
      'source': 'National Health Mission: National Immunization Schedule',
      'sourceUrl':
          'https://nhm.gov.in/New_Updates_2018/NHM_Components/Immunization/report/National_%20Immunization_Schedule.pdf',
      'reviewStatus': 'clinical_review_required',
      'lastReviewed': null,
    },

    // ----------------------------------------------------- Government schemes
    {
      'id': 'government_maternal_benefits',
      'topic': 'Government Maternal Health Benefits (JSSK)',
      'category': 'government_services',
      'keywords': [
        'benefit',
        'benefits',
        'scheme',
        'schemes',
        'free delivery',
        'free transport',
        'free medicine',
        'free blood',
        'jssk',
        'transport',
        'delivery cost',
      ],
      'content':
          'Janani Shishu Suraksha Karyakram (JSSK) gives pregnant women in '
          'government health facilities free delivery including C-section, '
          'free medicines, tests, blood and food during the stay, and free '
          'transport from home, between facilities on referral, and back '
          'home. Sick newborns and infants also get free treatment. Confirm '
          'local arrangements with your ASHA or health facility.',
      'source': 'National Health Mission: Janani Shishu Suraksha Karyakram',
      'sourceUrl':
          'https://nhm.gov.in/index4.php?lang=1&level=0&lid=171&linkid=150',
      'reviewStatus': 'official_source_checked_editorial_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'jsy_benefit',
      'topic': 'Janani Suraksha Yojana Cash Assistance',
      'category': 'government_services',
      'keywords': [
        'jsy',
        'janani suraksha yojana',
        'cash',
        'cash assistance',
        'money for delivery',
        'cash benefit',
        'bpl',
      ],
      'content':
          'Janani Suraksha Yojana (JSY) gives cash assistance for delivering '
          'in a health facility. In low-performing states all women '
          'delivering in government centres are eligible. In other states, '
          'which include Karnataka, it is for women from BPL, SC or ST '
          'households. The amount differs between rural and urban areas, so '
          'ask your ASHA what applies to you.',
      'source': 'National Health Mission: Janani Suraksha Yojana',
      'sourceUrl':
          'https://nhm.gov.in/index1.php?lang=1&level=3&sublinkid=841&lid=309',
      'reviewStatus': 'official_source_checked_editorial_review_required',
      'lastReviewed': null,
    },
    {
      'id': 'pmsma_benefit',
      'topic': 'Pradhan Mantri Surakshit Matritva Abhiyan',
      'category': 'government_services',
      'keywords': [
        'pmsma',
        'free checkup',
        'free check up',
        'monthly antenatal checkup',
        'government pregnancy checkup',
        'red sticker',
        'green sticker',
        'high risk pregnancy',
      ],
      'content':
          'PMSMA offers antenatal check-ups on the 9th of every month at '
          'government facilities for women in the second and third '
          'trimesters, including tests and iron-folic acid and calcium '
          'tablets. A red sticker on the Mother and Child Protection card '
          'marks a high-risk pregnancy that needs closer follow-up. Ask your '
          'ASHA which facility takes part.',
      'source':
          'National Health Mission: Pradhan Mantri Surakshit Matritva Abhiyan',
      'sourceUrl':
          'https://nhm.gov.in/index1.php?lang=1&level=3&sublinkid=1308&lid=689',
      'reviewStatus': 'official_source_checked_editorial_review_required',
      'lastReviewed': null,
    },
  ];
}
