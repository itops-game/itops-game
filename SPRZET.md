# Składanie serwera

W magazynie szafki **A** i **B** mieszczą części serwerowe i punkty dostępowe Wi-Fi, a regał **C** zawiera sprzęt sieciowy i UPS-y. Szafki A i B mają niezależne zapasy, w tym po sześć sztuk każdej karty graficznej i po dwie sztuki każdego chłodzenia.

Wybierz obudowę i przenieś ją na stół roboczy. Klawisz **E** służy do podnoszenia i odkładania. Na półkach liczba po znaku × oznacza liczbę dostępnych sztuk. Pokrywę zdejmiesz tylko na stole roboczym. Jeśli serwer jest w szafie, wysuń go klawiszem **E**, zdejmij klawiszem **R** i połóż na stole. Na podłodze **E** podnosi cały serwer.

Śrubokręt leży na pomarańczowej tacce przy prawej przedniej krawędzi stołu roboczego w magazynie. Wyceluj w niego i naciśnij **E** lub wybierz **Weź śrubokręt z blatu** w panelu serwisowym. Przyda się do przykręcania płyty głównej, chłodzeń CPU, szyn i uchwytów urządzeń. Zasilacze wsuwasz i wyjmujesz bez narzędzi we wszystkich obudowach.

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

Wszystkie karty mają pełną wysokość. Znajdziesz je na dwóch półkach pod punktami dostępowymi w szafkach A i B. Panel serwisowy podaje sumę VRAM zamontowanych kart.

| Długość | Vela z wentylatorami | Ion z chłodzeniem pasywnym |
|---|---|---|
| 182 mm | 50 (8 GB), 60 Duo (12 GB), 70 (16 GB) | P20 (12 GB), P40 (24 GB), P60 (48 GB) |
| 262 mm | 80 Pro (20 GB), X90 (24 GB), X100 (32 GB) | P80 (80 GB), P100 (96 GB), P120 (128 GB) |

G4 ma sześć fabrycznie zamontowanych wentylatorów pod czterema zatokami oraz sześć miejsc na wentylatory wewnątrz. Przed założeniem GPU zamontuj procesory, nałóż pastę, przykręć chłodzenia i włóż RAM. Żeby zmienić te części, wyjmij wszystkie karty graficzne z G4.

## Karty sieciowe i PCIe

Każdy serwer ma jeden wbudowany port RJ45 i osobne miejsce na kartę sieciową. Panel serwisowy zlicza porty według rodzaju złącza. W szafkach A i B są po dwie sztuki każdego wariantu.

| Złącze | Liczba portów | Prędkość jednego portu |
|---|---|---|
| RJ45 | 2 | 1 Gb/s |
| RJ45 | 4 | 2,5 Gb/s |
| RJ45 | 2 | 10 Gb/s |
| SFP | 2 | 1 Gb/s |
| SFP+ | 4 | 10 Gb/s |
| SFP28 | 2 | 25 Gb/s |

W dodatkowym gnieździe PCIe można zamontować drugą kartę sieciową (łącznie do dziewięciu portów) albo kartę na cztery dyski NVMe. W R2, R3 i R4 gniazdo PCIe przyjmuje również krótką kartę graficzną. G4 ma osobne miejsca na sześć GPU. Po wybraniu karty LAN, karty NVMe lub dysku M.2 możesz kliknąć gniazdo w panelu po prawej.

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

## Punkty dostępowe Wi-Fi

Na najwyższej półce szafek **A** i **B** znajdziesz cztery modele z wejściem PoE.

| Model | Wi-Fi | Port RJ45 |
|---|---|---|
| Nuvio Halo | 6 | 1 Gb/s |
| Klynt Wall | 6 | 2,5 Gb/s |
| Lunera Arc | 6E | 2,5 Gb/s |
| Straton AX7 | 7 | 10 Gb/s |

Weź urządzenie i wyceluj w okrągły uchwyt z napisem **AP**. Dwa uchwyty są na zewnętrznych ścianach serwerowni i magazynu, a dwa na suficie biura. Naciśnij **E**, żeby zatrzasnąć urządzenie w uchwycie. Aby je zdjąć, zwolnij ręce i naciśnij **R**.

## Regał C · sprzęt sieciowy i UPS-y

Regał C stoi obok drzwi magazynu. Każda połowa regału ma cztery kolumny oznaczone nazwami producentów. W tabeli modele są wymienione w kolejności od górnej półki do dolnej w każdej kolumnie.

| Część regału | Producent | Modele | Sprzęt |
|---|---|---|---|
| Górna, 1 | Nuvio | S5, S8, Safe, Mesh, Air | Dwa switche, firewall i dwa routery Wi-Fi 6 |
| Górna, 2 | Klynt | R4, R6, R10, S10, S16 | Trzy routery i dwa switche |
| Górna, 3 | Tevora | RV8, P8, P16, P24, P48 | Router i cztery switche PoE |
| Górna, 4 | Lunera | R4s, R8, G8, S12, S24 | Dwa routery, firewall i dwa switche PoE |
| Dolna, 1 | Voltera | V700, V10, V15, V30, V60 | UPS-y 700, 1000, 1500, 3000 i 6000 VA |
| Dolna, 2 | Keystone | K8, K12, K16, K24, K48 | Patch panele na 8, 12, 16, 24 i 48 portów |
| Dolna, 3 | Cindral | F4, F6, F10, F16, F24 | Firewalle z 4–24 portami RJ45 |
| Dolna, 4 | Straton | R12, G12, X16F, X24, X48 | Router, firewall i trzy switche, w tym X16F z 16 gniazdami SFP+ |

Wyceluj w model, żeby zobaczyć jego parametry, sugerowaną wielkość instalacji i wymagane miejsce w szafie. Żeby zwrócić urządzenie, wyceluj w dowolne miejsce na regale C i naciśnij **E** lub **Q**. Sprzęt wraca pod swoją etykietę.

Gra dodaje półkę montażową do modeli biurkowych. Wybierz wolne miejsca bez szyn i przykręć uchwyty śrubokrętem. Klawisz **R** rozpoczyna demontaż.

Większość urządzeń zajmuje 1U. Patch panel K48, switch P48 i UPS-y V15 oraz V30 zajmują 2U. Router Mesh i UPS V60 wymagają 3U. Anteny routera Nuvio Air i pionowa obudowa UPS-a V700 wymagają po 4U. W szafach 4U i 6U mieszczą się wszystkie modele poza głębokimi V30 i V60.

Wszystkie firewalle i modele sieciowe dla dużych firm, w tym AP Straton AX7, mają niebieskie złącze **CONSOLE**. W zależności od modelu jest to port szeregowy RJ45 lub USB-C. Port konsolowy nie zwiększa liczby portów LAN. Gra pokazuje złącza i oznaczenia na modelach 3D. Nie symuluje terminala, przepływu danych, zasięgu Wi-Fi, zasilania PoE ani pracy baterii.

## Szafy rack 19″ w serwerowni

| Położenie | Modele | Co można zamontować |
|---|---|---|
| Na podłodze | A1 42U, A2 36U, B1 24U, B2 18U | Serwery na szynach, sprzęt sieciowy i UPS-y |
| Na przeciwległej ścianie | W1 12U, W2 9U | Serwery na szynach, sprzęt sieciowy i UPS-y |
| Na tej samej ścianie, z pomarańczowym oznaczeniem LAN | W3 6U, W4 4U | Sprzęt sieciowy, UPS V700, V10 i V15 |

Wózek z szynami stoi przy prawej ścianie. Tylko szafy stojące można wysuwać na kółkach klawiszem **F**.

Weź śrubokręt ze stołu roboczego w magazynie i otwórz drzwi szafy. Wysokość montażu wybierzesz kółkiem myszy lub klawiszami **W** i **S**. Zatwierdź pozycję klawiszem **E**. Przytrzymaj **E** lub lewy przycisk myszy, żeby dokręcić śruby po lewej, a potem po prawej stronie.

Poziom szyn wyznacza dolną krawędź serwera. Dla 4U na szynach U12 zostaw wolne U12–U15. Przy wyborze pozycji gra pomija miejsca, w których obudowa kolidowałaby z innym sprzętem lub szynami.

Uchwyty zasłaniają otwory na całej wysokości zamontowanego sprzętu. Po wyjęciu serwera dolny poziom pozostaje zasłonięty do chwili odkręcenia szyn.
