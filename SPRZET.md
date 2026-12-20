# Składanie serwera

W magazynie szafki **A** i **B** mieszczą części serwerowe, a regał **C** zawiera sprzęt sieciowy i UPS-y. Szafki A i B mają niezależne zapasy, w tym po sześć sztuk każdej karty graficznej i po dwie sztuki każdego chłodzenia.

Wybierz obudowę i przenieś ją na stół roboczy. Klawisz **E** służy do podnoszenia i odkładania. Na półkach liczba po znaku × oznacza liczbę dostępnych sztuk. Pokrywę zdejmiesz tylko na stole roboczym. Jeśli serwer jest w szafie, wysuń go klawiszem **E**, zdejmij klawiszem **R** i połóż na stole. Na podłodze **E** podnosi cały serwer.

Do płyty głównej i chłodzeń CPU weź śrubokręt z czerwonej skrzynki. Zasilacze wsuwasz i wyjmujesz bez narzędzi we wszystkich obudowach.

## Płyty, procesory i pamięć

| Płyta | Podstawka | Pasujące procesory | RAM |
|---|---|---|---|
| Velqiron VX-4E | VQ4 | VX-16, VX-24 | DDR4 |
| Velqiron VQ-2D | VQ5 | VQ-32, VQ-48 | DDR5 |
| Orvexa OR-4S | OX7 | OR-24, OR-32 | DDR4 |
| Orvexa OX-2D | OX8 | OX-64, OX-96 | DDR5 |

Każda płyta ma dwa gniazda CPU, 16 gniazd RAM i jedno M.2. Moduły DDR4 mają 16, 32 lub 64 GB, a DDR5 mają 32, 64 lub 128 GB. Panel serwisowy sumuje pamięć systemową oddzielnie od pamięci kart graficznych.

Do każdego procesora dobierz chłodzenie tej samej marki. W obu gniazdach można użyć różnych wersji chłodzenia. Każde wymaga pasty i przykręcenia.

| Procesory | Pasywne | Z wentylatorem |
|---|---|---|
| Velqiron VQ4 i VQ5 | Fin V | Flow V |
| Orvexa OX7 i OX8 | Fin O | Flow O |

1. Przykręć płytę, przytrzymując **E** lub lewy przycisk myszy.
2. Osadź zgodny procesor, nałóż pastę i przykręć chłodzenie.
3. Zamontuj pamięć i karty rozszerzeń. Pomarańczowy opis części na liście po lewej oznacza, że w tej chwili nie ma dla niej odpowiedniego miejsca. Najedź na nią, aby sprawdzić przyczynę.
4. Wsuń dyski i zasilacze. HDD wymaga sanek, a SSD adaptera.
5. Załóż pokrywę. Po wyjściu z serwisu użyj **R**, żeby zabrać serwer ze stołu.

Do demontażu użyj **R** nad częścią lub kliknij jej nazwę na liście po prawej. Przy przykręconych częściach przytrzymaj **E** lub lewy przycisk myszy, aby odkręcić śruby.

## Obudowy i karty

| Obudowa | Zasilacze | Wspólne zatoki 3,5″ | Grafika |
|---|---:|---:|---|
| 1U R1 Edge | 1 | 4 | Brak miejsca na pełnowymiarową kartę |
| 2U R2 | 2 | 4 | 1 × 182 mm |
| 3U R3 Core | 2 | 8 | 1 × 182 mm |
| 4U R4 Vault | 4 | 12 | 1 × 182 mm |
| 4U G4 GPU | 4 | 4 | 6 × 182 lub 262 mm |

Wszystkie karty mają pełną wysokość. Znajdziesz je na dwóch najwyższych półkach każdej szafki. Panel serwisowy podaje sumę VRAM zamontowanych kart.

| Długość | Vela z wentylatorami | Ion z chłodzeniem pasywnym |
|---|---|---|
| 182 mm | 50 (8 GB), 60 Duo (12 GB), 70 (16 GB) | P20 (12 GB), P40 (24 GB), P60 (48 GB) |
| 262 mm | 80 Pro (20 GB), X90 (24 GB), X100 (32 GB) | P80 (80 GB), P100 (96 GB), P120 (128 GB) |

G4 ma sześć fabrycznie zamontowanych wentylatorów pod czterema zatokami oraz sześć miejsc na wentylatory wewnątrz. Przed założeniem GPU zamontuj procesory, nałóż pastę, przykręć chłodzenia i włóż RAM. Żeby zmienić te części, wyjmij wszystkie karty graficzne z G4.

Każdy serwer ma jeden wbudowany port LAN i osobne miejsce na kartę sieciową z dwoma portami. W dodatkowym gnieździe PCIe można zamontować drugą kartę sieciową (łącznie pięć portów LAN) albo kartę na cztery dyski NVMe. W R2, R3 i R4 gniazdo PCIe przyjmuje również krótką kartę graficzną. G4 ma osobne miejsca na sześć GPU. Po wybraniu karty LAN, karty NVMe lub dysku M.2 możesz kliknąć gniazdo w panelu po prawej.

Zasilacze mają 800, 1200, 1600 lub 2400 W. Panel pokazuje sumę mocy znamionowych. Gra nie oblicza poboru prądu ani rezerwy mocy.

## Dyski

1. Wybierz na stole **sanki 3,5″ do HDD** albo **adapter 2,5″ → 3,5″ do SSD**. Kamera pokaże przód serwera. Klawisz **F** przełącza między przodem a wnętrzem.
2. Kliknij dowolną wolną zatokę. Wybierz pasujący dysk i kliknij tę samą zatokę. Numeracja biegnie od lewej do prawej, od najwyższego rzędu.
3. Aby wymienić dysk, wskaż jego uchwyt i naciśnij **R**. Mocowanie pozostanie na miejscu. Naciśnij **R** ponownie, żeby wyjąć je przed zmianą rodzaju dysku.

Dyski M.2 NVMe montuje się bez sanek i adapterów 2,5″.

| Seria | HDD | SSD | M.2 NVMe |
|---|---|---|---|
| Core · niebieska | 4 TB SATA | 960 GB SATA | 1 TB PCIe 4.0 |
| Vault · czerwona | 12 TB SAS | 3,84 TB SAS | 2 TB PCIe 4.0 |
| Apex · złota | 22 TB SAS | 7,68 TB SAS | 4 TB PCIe 5.0 |

## Regał C · sprzęt sieciowy i UPS-y

Regał C stoi przy ścianie obok drzwi magazynu. Kolumny odpowiadają wielkości instalacji, a wiersze poniżej są w tej samej kolejności co półki od góry.

| Sprzęt | Dom | Mała firma | Średnia firma | Duża firma |
|---|---|---|---|---|
| Router | Nuvio Air · 5 RJ45, Wi-Fi 6 | Klynt R6 · 6 RJ45, 1 SFP | Lunera R8 · 8 RJ45, 2 SFP+ | Straton R12 · 12 RJ45, 8 SFP+ |
| Switch | Nuvio S5 · 5 RJ45 | Tevora P8 · 8 RJ45 PoE, 2 SFP | Lunera S24 · 24 RJ45 PoE, 4 SFP+ | Straton X48 · 48 RJ45, 6 SFP+ |
| Firewall | Cindral F4 · 4 RJ45 | Cindral F6 · 6 RJ45 | Cindral F10 · 10 RJ45, 2 SFP+ | Cindral F16 · 16 RJ45, 4 SFP+ |
| Patch panel | Keystone K8 · 8 portów | Keystone K12 · 12 portów | Keystone K24 · 24 porty | Keystone K48 · 48 portów |
| UPS | Voltera V700 · 700 VA | Voltera V15 · 1500 VA | Voltera V30 · 3000 VA | Voltera V60 · 6000 VA |

Wyceluj w model, żeby zobaczyć jego parametry i wymagane miejsce w szafie. Gra dodaje półkę montażową do modeli biurkowych. Wybierz wolne miejsca bez szyn i przykręć uchwyty śrubokrętem. Klawisz **R** rozpoczyna demontaż.

Większość urządzeń zajmuje 1U. Patch panel K48 oraz UPS-y V15 i V30 zajmują 2U, a V60 zajmuje 3U. Anteny routera Nuvio Air i pionowa obudowa UPS-a V700 wymagają po 4U. W szafach 4U i 6U mieszczą się wszystkie modele poza głębokimi V30 i V60.

Diody, ekrany i oznaczenia portów są elementami modeli 3D. Gra nie symuluje przepływu danych, filtrowania ruchu ani pracy baterii.

## Szafy rack 19″ w serwerowni

| Położenie | Modele | Co można zamontować |
|---|---|---|
| Na podłodze | A1 42U, A2 36U, B1 24U, B2 18U | Serwery na szynach, sprzęt sieciowy i UPS-y |
| Na przeciwległej ścianie | W1 12U, W2 9U | Serwery na szynach, sprzęt sieciowy i UPS-y |
| Na tej samej ścianie, z pomarańczowym oznaczeniem LAN | W3 6U, W4 4U | Sprzęt sieciowy, UPS V700 i V15 |

Wózek z szynami stoi przy prawej ścianie. Tylko szafy stojące można wysuwać na kółkach klawiszem **F**.

Otwórz drzwi i weź śrubokręt ze skrzynki. Wysokość montażu wybierzesz kółkiem myszy lub klawiszami **W** i **S**. Zatwierdź pozycję klawiszem **E**. Przytrzymaj **E** lub lewy przycisk myszy, żeby dokręcić śruby po lewej, a potem po prawej stronie.

Poziom szyn wyznacza dolną krawędź serwera. Dla 4U na szynach U12 zostaw wolne U12–U15. Przy wyborze pozycji gra pomija miejsca, w których obudowa kolidowałaby z innym sprzętem lub szynami.
