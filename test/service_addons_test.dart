import 'package:edemand_partner/app/generalImports.dart';
import 'package:edemand_partner/data/model/handyman/handymanBookingServiceItem.dart';
import 'package:edemand_partner/ui/screens/booking/widgets/taxBreakdownRows.dart';
import 'package:edemand_partner/ui/screens/services/widgets/serviceAddonsSection.dart';
import 'package:edemand_partner/ui/widgets/bookedServicesCards.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> addon(
  final int id,
  final String name, {
  final int on = 0,
  final int approved = 1,
  final int own = 0,
  final int minutes = 0,
}) => {
  'id': id,
  'name': name,
  'names': {'en': name},
  'default_price': 10,
  'price': 12.5,
  'extra_minutes': minutes,
  'approved': approved,
  'is_enabled': on,
  'is_own': own,
};

final Map<String, dynamic> bookedSedan = {
  'service_id': 1,
  'title': 'Sedan Wash',
  'service_title': 'Sedan Wash',
  'quantity': 2,
  'price': 50,
  'discount_price': 40,
  'sub_total': 84,
  'units': [
    {
      'unit_no': 1,
      'car_plate_number': 'SED1',
      'addons': [
        {'id': 1, 'name': 'Tire Polish', 'price': 13.13, 'extra_minutes': 15},
        {'id': 2, 'name': 'Engine', 'price': 22.05, 'extra_minutes': 20},
      ],
    },
    {'unit_no': 2, 'car_plate_number': 'SED2', 'addons': <dynamic>[]},
  ],
};

/// The add-on form asks for the languages; the test has no server.
class _NoLanguages extends LanguageListCubit {
  @override
  Future<void> getLanguageList() async {}
}

void main() {
  late Directory storage;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    storage = await Directory.systemTemp.createTemp('addons-test');
    Hive.init(storage.path);
    await Hive.openBox(HiveRepository.languageBoxKey);
    await Hive.openBox(HiveRepository.userDetailBoxKey);
  });

  tearDownAll(() async {
    await Hive.close();
    await storage.delete(recursive: true);
  });

  Future<void> pump(final WidgetTester tester, final Widget child) async {
    tester.view.physicalSize = const Size(720, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => FetchSystemSettingsCubit()),
          BlocProvider(create: (_) => FetchCountrySettingsCubit()),
          BlocProvider(create: (_) => FetchServicesCubit()),
          BlocProvider<LanguageListCubit>(create: (_) => _NoLanguages()),
        ],
        child: MaterialApp(
          localizationsDelegates: const [AppLocalization.delegate],
          home: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('a service without the key has the feature switched off', () {
    expect(ServiceModel.fromJson({'id': '1'}).addons, isNull);
    expect(ServiceModel.fromJson({'id': '1', 'addons': []}).addons, isEmpty);
  });

  test('booked price is per car with tax, for provider and handyman', () {
    final provider = Services.fromJson({
      ...bookedSedan,
      'quantity': '2',
      'sub_total': '84.00',
    }).asBooked;
    final handyman = HandymanBookingServiceItem.fromJson(bookedSedan).asBooked;
    for (final BookedService s in [provider, handyman]) {
      expect(s.unitPrice, 42);
      expect(s.units.map((final u) => u.plate), ['SED1', 'SED2']);
      expect(BookedService.addonsTotal([s]), closeTo(35.18, 0.001));
      expect(BookedService.hasPlates([s]), isTrue);
    }
  });

  testWidgets('provider switches, prices and manages add-ons', (tester) async {
    final service = ServiceModel.fromJson({
      'id': '1',
      'addons': [
        addon(1, 'Tire Polish', on: 1, minutes: 15),
        addon(2, 'My Wax', own: 1, approved: 0),
      ],
    });
    await pump(tester, ServiceAddonsSection(service: service));
    expect(find.text('Linked Add-ons (1)'), findsOneWidget);
    expect(find.text('Tire Polish'), findsNothing);

    await tester.tap(find.text('Linked Add-ons (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Tire Polish'), findsOneWidget);
    expect(find.text('+15 min'), findsOneWidget);
    expect(find.text('Waiting for approval'), findsOneWidget);
    // Only the provider's own add-on can be edited and deleted.
    expect(find.bySemanticsLabel('Edit'), findsOneWidget);
    expect(find.bySemanticsLabel('Delete'), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
    // One price pencil per add-on, plus the edit button of the own one.
    expect(find.byIcon(Icons.edit_outlined), findsNWidgets(3));

    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await tester.pumpAndSettle();
    expect(find.text('Your price for this service'), findsOneWidget);
    expect(find.text('12.5'), findsOneWidget);
    expect(find.textContaining('Use default price'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '');
    await tester.tap(find.byType(CustomRoundedButton));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid price'), findsOneWidget);
    Navigator.of(tester.element(find.byType(TextFormField))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create your own add-on'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CustomRoundedButton));
    await tester.pumpAndSettle();
    expect(find.text('Enter a name'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('handyman only sees the add-ons that are on', (tester) async {
    final service = ServiceModel.fromJson({
      'id': '1',
      'addons': [addon(1, 'Tire Polish', on: 1), addon(2, 'Engine', own: 1)],
    });
    await pump(tester, ServiceAddonsSection(service: service, readOnly: true));
    await tester.tap(find.text('Linked Add-ons (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Tire Polish'), findsOneWidget);
    expect(find.text('Engine'), findsNothing);
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
    expect(find.text('Create your own add-on'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a booking shows one card per car and both totals', (
    tester,
  ) async {
    final services = <BookedService>[HandymanBookingServiceItem.fromJson(bookedSedan).asBooked];
    await pump(
      tester,
      Column(
        children: [
          BookedServicesCards(
            services: services,
            currencySymbol: 'AED',
            decimalPlaces: 2,
          ),
          TaxBreakdownRows(
            breakdown: TaxBreakdown.fromJson({
              'services': {'title': 'Services', 'total_with_tax': 119.18},
            }),
            addonsTotal: BookedService.addonsTotal(services),
            currencySymbol: 'AED',
            decimalPlaces: 2,
          ),
        ],
      ),
    );
    expect(find.text('SED1'), findsOneWidget);
    expect(find.text('SED2'), findsOneWidget);
    expect(find.text('Add-on Services (2)'), findsOneWidget);
    expect(find.text('No Add-on Services'), findsOneWidget);
    expect(find.text('Services Total'), findsOneWidget);
    expect(find.textContaining('84.00'), findsOneWidget);
    expect(find.textContaining('35.18'), findsOneWidget);
    expect(find.textContaining('119.18'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
