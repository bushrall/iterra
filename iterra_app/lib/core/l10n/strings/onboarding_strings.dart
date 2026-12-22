import '../app_strings.dart';

/// Welcome, language, registration, login, verification, preferences, permission.
extension OnboardingStrings on AppStrings {
  String get secondLife => t('Second life', 'Seconde vie', 'حياة ثانية');
  String get verifiedHandover => t('Verified handover', 'Remise vérifiée', 'تسليم موثّق');
  String get welcomeKicker => t('The second-hand archive · Algeria', 'L’archive de l’occasion · Algérie', 'أرشيف المستعمل · الجزائر');
  String get welcomeHeadline => t('Use it again. *Pass it on.*', 'Utilise-le encore. *Fais-le circuler.*', 'استعمله من جديد. *ومرّره لغيرك.*');
  String get welcomeBody => t('Pre-loved goods from across Algeria, with a handover you can trust.',
      'Des objets de seconde main partout en Algérie, avec une remise vérifiée.', 'أغراض مستعملة من كل أنحاء الجزائر، مع تسليم موثّق.');
  String get continueWithEmail => t('Continue with email', 'Continuer avec un e-mail', 'المتابعة بالبريد الإلكتروني');
  String get haveAccount => t('I already have an account', 'J’ai déjà un compte', 'لدي حساب بالفعل');
  String get termsShort => t('By continuing you accept the Terms and Privacy Policy.',
      'En continuant, tu acceptes les Conditions et la Politique de confidentialité.', 'بالمتابعة فإنك توافق على الشروط وسياسة الخصوصية.');
  String get chooseLanguage => t('Choose language', 'Choisir la langue', 'اختر اللغة');

  // Language pick
  String stepOf(int a, int b) => t('Step $a of $b', 'Étape $a sur $b', 'الخطوة $a من $b');
  String get languageHeadline => t('Which language *feels like home?*', 'Dans quelle langue *te sens-tu chez toi ?*', 'بأي لغة *تشعر أنك في بيتك؟*');
  String get languageBody => t('You can switch any time in Settings. Prices always use Western digits.',
      'Modifiable à tout moment dans les Réglages. Les prix restent en chiffres occidentaux.', 'يمكنك التغيير في أي وقت من الإعدادات. تبقى الأسعار بالأرقام الغربية.');

  // Register / login
  String get registerHeadline => t('Open your *archive.*', 'Ouvre ton *archive.*', 'افتح *أرشيفك.*');
  String get registerBody => t('An account lets you save, message, make offers and confirm handovers.',
      'Un compte pour enregistrer, écrire, faire des offres et confirmer les remises.', 'الحساب يتيح لك الحفظ والمراسلة وتقديم العروض وتأكيد التسليم.');
  String get displayName => t('Display name', 'Nom affiché', 'الاسم الظاهر');
  String get displayNameHint => t('Shown on your public profile.', 'Visible sur ton profil public.', 'يظهر في ملفك العام.');
  String get email => t('Email', 'E-mail', 'البريد الإلكتروني');
  String get password => t('Password', 'Mot de passe', 'كلمة المرور');
  String get passwordStrong => t('Strong enough · 10+ characters', 'Assez solide · 10 caractères et plus', 'قوية بما يكفي · 10 أحرف أو أكثر');
  String get passwordOk => t('Okay · add numbers or symbols', 'Correct · ajoute chiffres ou symboles', 'مقبولة · أضف أرقامًا أو رموزًا');
  String get passwordWeak => t('Too short · 8 characters minimum', 'Trop court · 8 caractères minimum', 'قصيرة جدًا · 8 أحرف على الأقل');
  String get createAccount => t('Create account', 'Créer le compte', 'إنشاء الحساب');
  String get orContinueWith => t('or continue with', 'ou continuer avec', 'أو تابع عبر');
  String get alreadyRegistered => t('Already registered?', 'Déjà inscrit·e ?', 'لديك حساب؟');
  String get logIn => t('Log in', 'Se connecter', 'تسجيل الدخول');
  String get createAnAccount => t('Create an account', 'Créer un compte', 'أنشئ حسابًا');
  String get loginHeadline => t('Let’s help you find\nsomething that truly\nfits *you*', 'Trouvons l’objet\nqui te ressemble\n*vraiment*', 'دعنا نساعدك\nفي إيجاد ما\nيناسبك *حقًا*');
  String get loginSub => t('Pre-loved pieces from people near you,\nwith a handover you can trust.',
      'Des objets de seconde main près de chez toi,\navec une remise de confiance.', 'أغراض مستعملة من أشخاص قريبين منك،\nمع تسليم موثوق.');
  String get forgot => t('Forgot?', 'Oublié ?', 'نسيت؟');
  String get forgotSent => t('Reset link sent to your email', 'Lien de réinitialisation envoyé', 'أُرسل رابط إعادة التعيين إلى بريدك');
  String passwordMismatch(int left) => t('Password doesn’t match · $left ${left == 1 ? 'try' : 'tries'} left',
      'Mot de passe incorrect · $left essai${left == 1 ? '' : 's'} restant${left == 1 ? '' : 's'}', 'كلمة المرور غير مطابقة · بقيت $left محاولة');
  String get loginLocked => t('Too many tries · wait a moment, or reset your password',
      'Trop d’essais · patiente un instant ou réinitialise ton mot de passe', 'محاولات كثيرة · انتظر قليلًا أو أعد تعيين كلمة المرور');
  String get unknownEmail => t('No account with this email', 'Aucun compte avec cet e-mail', 'لا يوجد حساب بهذا البريد');
  String get logInWithEmail => t('Log in with Email', 'Se connecter par e-mail', 'تسجيل الدخول بالبريد');
  String get continueGoogle => t('Continue with Google', 'Continuer avec Google', 'المتابعة عبر Google');
  String get termsLead => t('By continuing, you agree to Iterra’s', 'En continuant, tu acceptes les', 'بالمتابعة، أنت توافق على');
  String get termsOfService => t('Terms of Service', 'Conditions d’utilisation', 'شروط الخدمة');
  String get and => t('and', 'et la', 'و');
  String get privacyPolicy => t('Privacy Policy', 'Politique de confidentialité', 'سياسة الخصوصية');
  String get demoAccountHint => t('Demo: meriem.a@mail.dz · secondlife', 'Démo : meriem.a@mail.dz · secondlife', 'تجريبي: meriem.a@mail.dz · secondlife');

  // Verify
  String get checkInbox => t('Check your inbox', 'Vérifie ta boîte', 'تحقق من بريدك');
  String get enterCodeSentTo => t('Enter the code we sent to', 'Saisis le code envoyé à', 'أدخل الرمز المرسل إلى');
  String get resendIn => t('Resend in', 'Renvoyer dans', 'إعادة الإرسال خلال');
  String get resendCode => t('Resend code', 'Renvoyer le code', 'أعد إرسال الرمز');
  String get codeResent => t('New code sent', 'Nouveau code envoyé', 'تم إرسال رمز جديد');
  String get wrongCode => t('That code isn’t right. Check the email and try again.', 'Ce code n’est pas bon. Vérifie l’e-mail et réessaie.', 'الرمز غير صحيح. تحقق من البريد وحاول مجددًا.');
  String get demoVerifyCode => t('Demo code: 482917', 'Code de démo : 482917', 'الرمز التجريبي: 482917');

  // Preferences
  String get skip => t('Skip', 'Passer', 'تخطي');
  String get prefsHeadline => t('What are you *looking for?*', 'Que cherches-tu *en ce moment ?*', 'عمّ *تبحث؟*');
  String get prefsBody => t('We use this to fill your For You feed, and we always show why an item was suggested.',
      'Cela alimente ton fil Pour toi, et on t’explique toujours pourquoi un objet t’est proposé.', 'نستخدم هذا لملء صفحة «لك»، ونوضح دائمًا سبب اقتراح كل غرض.');
  String get categoriesLabel => t('Categories', 'Catégories', 'الفئات');
  String get clothingSize => t('Clothing size', 'Taille de vêtements', 'مقاس الملابس');
  String get budget => t('Budget', 'Budget', 'الميزانية');
  String get yourWilaya => t('Your wilaya', 'Ta wilaya', 'ولايتك');
  String get buildMyFeed => t('Build my feed', 'Créer mon fil', 'أنشئ صفحتي');
  String get pickOneCategory => t('Pick at least one category', 'Choisis au moins une catégorie', 'اختر فئة واحدة على الأقل');

  // Notification permission
  String get permHeadline => t('Don’t miss the *right moment.*', 'Ne rate pas le *bon moment.*', 'لا تفوّت *اللحظة المناسبة.*');
  String get permBody => t('Offers expire and good items go fast. We only notify you about offers, reservations, handovers, price drops and saved searches.',
      'Les offres expirent et les bons objets partent vite. On te prévient seulement pour les offres, réservations, remises, baisses de prix et recherches enregistrées.',
      'العروض تنتهي والأغراض الجيدة تُباع بسرعة. نُعلمك فقط بالعروض والحجوزات والتسليم وانخفاض الأسعار وعمليات البحث المحفوظة.');
  String get allowNotifications => t('Allow notifications', 'Autoriser les notifications', 'السماح بالإشعارات');
  String get notNow => t('Not now', 'Plus tard', 'ليس الآن');
  String get permPreview1 => t('Thoraya countered at 8 000 DZD', 'Thoraya propose 8 000 DA', 'ثريا عرضت 8 000 دج');
  String get permPreview2 => t('3 new matches for “Wool coat”', '3 nouveautés pour « Manteau laine »', '3 نتائج جديدة لـ «معطف صوف»');
  String get permPreview3 => t('Price drop: smartwatch now 16 500', 'Baisse : montre à 16 500', 'انخفاض: الساعة الآن 16 500');
}
