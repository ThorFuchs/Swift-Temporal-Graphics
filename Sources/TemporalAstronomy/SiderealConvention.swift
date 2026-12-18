/// Interoperability identifiers only. No Swiss Ephemeris code or runtime dependency.
public enum SiderealConvention: Int, CaseIterable, Hashable, Sendable {
    case faganBradley = 0
    case lahiri = 1
    case deLuce = 2
    case raman = 3
    case ushashashi = 4
    case krishnamurti = 5
    case djwhalKhul = 6
    case yukteshwar = 7
    case jnBhasin = 8
    case babylonianKugler1 = 9
    case babylonianKugler2 = 10
    case babylonianKugler3 = 11
    case babylonianHuber = 12
    case babylonianEtaPiscium = 13
    case aldebaran15Taurus = 14
    case hipparchos = 15
    case sassanian = 16
    case galacticCenter0Sagittarius = 17
    case j2000 = 18
    case j1900 = 19
    case b1950 = 20
    case suryaSiddhanta = 21
    case suryaSiddhantaMeanSun = 22
    case aryabhata = 23
    case aryabhataMeanSun = 24
    case ssRevati = 25
    case ssCitra = 26
    case trueCitra = 27
    case trueRevati = 28
    case truePushya = 29
    case galacticCenterGilBrand = 30
    case galacticEquatorIAU1958 = 31
    case galacticEquatorTrue = 32
    case galacticEquatorMula = 33
    case galacticAlignmentMardyks = 34
    case trueMula = 35
    case galacticCenterMulaWilhelm = 36
    case aryabhata522 = 37
    case babylonianBritton = 38
    case trueSheoran = 39
    case galacticCenterCochrane = 40
    case galacticEquatorFiorenza = 41
    case valensMoon = 42
    case lahiri1940 = 43
    case lahiriVP285 = 44
    case krishnamurtiVP291 = 45
    case lahiriICRC = 46

    public static let catalogueRevision = "swisseph-2.10.04-47"
    public static let referenceCommit = "e28c26536716e03c4530c93d08996e8d1fbb6a23"
    public static let referenceHeaderBlob = "6c5baff92c64c64da6447c7b8044efe6ffd1480e"

    /// Actual public header symbol; the display label is project-owned.
    public var providerSymbol: String { Self.symbols[rawValue] }
    public var displayName: String { Self.names[rawValue] }
    public var isStandardEquinox: Bool { self == .j2000 || self == .j1900 || self == .b1950 }

    private static let symbols = [
        "SE_SIDM_FAGAN_BRADLEY",
        "SE_SIDM_LAHIRI",
        "SE_SIDM_DELUCE",
        "SE_SIDM_RAMAN",
        "SE_SIDM_USHASHASHI",
        "SE_SIDM_KRISHNAMURTI",
        "SE_SIDM_DJWHAL_KHUL",
        "SE_SIDM_YUKTESHWAR",
        "SE_SIDM_JN_BHASIN",
        "SE_SIDM_BABYL_KUGLER1",
        "SE_SIDM_BABYL_KUGLER2",
        "SE_SIDM_BABYL_KUGLER3",
        "SE_SIDM_BABYL_HUBER",
        "SE_SIDM_BABYL_ETPSC",
        "SE_SIDM_ALDEBARAN_15TAU",
        "SE_SIDM_HIPPARCHOS",
        "SE_SIDM_SASSANIAN",
        "SE_SIDM_GALCENT_0SAG",
        "SE_SIDM_J2000",
        "SE_SIDM_J1900",
        "SE_SIDM_B1950",
        "SE_SIDM_SURYASIDDHANTA",
        "SE_SIDM_SURYASIDDHANTA_MSUN",
        "SE_SIDM_ARYABHATA",
        "SE_SIDM_ARYABHATA_MSUN",
        "SE_SIDM_SS_REVATI",
        "SE_SIDM_SS_CITRA",
        "SE_SIDM_TRUE_CITRA",
        "SE_SIDM_TRUE_REVATI",
        "SE_SIDM_TRUE_PUSHYA",
        "SE_SIDM_GALCENT_RGILBRAND",
        "SE_SIDM_GALEQU_IAU1958",
        "SE_SIDM_GALEQU_TRUE",
        "SE_SIDM_GALEQU_MULA",
        "SE_SIDM_GALALIGN_MARDYKS",
        "SE_SIDM_TRUE_MULA",
        "SE_SIDM_GALCENT_MULA_WILHELM",
        "SE_SIDM_ARYABHATA_522",
        "SE_SIDM_BABYL_BRITTON",
        "SE_SIDM_TRUE_SHEORAN",
        "SE_SIDM_GALCENT_COCHRANE",
        "SE_SIDM_GALEQU_FIORENZA",
        "SE_SIDM_VALENS_MOON",
        "SE_SIDM_LAHIRI_1940",
        "SE_SIDM_LAHIRI_VP285",
        "SE_SIDM_KRISHNAMURTI_VP291",
        "SE_SIDM_LAHIRI_ICRC"
    ]
    private static let names = [
        "Fagan/Bradley",
        "Lahiri",
        "De Luce",
        "Raman",
        "Ushashashi",
        "Krishnamurti",
        "Djwhal Khul",
        "Yukteshwar",
        "J. N. Bhasin",
        "Babylonian – Kugler 1",
        "Babylonian – Kugler 2",
        "Babylonian – Kugler 3",
        "Babylonian – Huber",
        "Babylonian – Eta Piscium",
        "Aldebaran at 15° Taurus",
        "Hipparchos",
        "Sassanian",
        "Galactic center at 0° Sagittarius",
        "J2000",
        "J1900",
        "B1950",
        "Surya Siddhanta",
        "Surya Siddhanta – mean Sun",
        "Aryabhata",
        "Aryabhata – mean Sun",
        "SS Revati",
        "SS Citra",
        "True Citra",
        "True Revati",
        "True Pushya",
        "Galactic center – Gil Brand",
        "Galactic equator – IAU 1958",
        "Galactic equator",
        "Galactic equator – mid-Mula",
        "Mardyks",
        "True Mula",
        "Galactic center – Wilhelm",
        "Aryabhata 522",
        "Babylonian – Britton",
        "Sheoran",
        "Galactic center – Cochrane",
        "Galactic equator – Fiorenza",
        "Vettius Valens",
        "Lahiri 1940",
        "Lahiri VP285",
        "Krishnamurti VP291",
        "Lahiri ICRC"
    ]
}
