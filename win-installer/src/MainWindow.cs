using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Shapes;
using System.Windows.Threading;
using Microsoft.Win32;

namespace RanitaxInstaller
{
    public sealed class MainWindow : Window
    {
        private readonly string _preIso;
        private readonly string _preMode;
        private PcDiagnostics _diag;
        private string _selectedIsoPath = "";
        private string _selectedMode = "nousb"; // nousb | usb
        private CancellationTokenSource _cts;
        private bool _busy;
        private int _currentStep = -1;
        private double _lastPct;
        private bool _isNoUsbHovered;
        private bool _isUsbHovered;

        private Grid _rootGrid;
        private Border _dropOverlay;
        private Border _logoBox;
        private Ellipse _logoGlow;
        private Ellipse _diagDot;
        private TextBlock _diagBadge;
        private Border _adminPill;

        private Border[] _stepCircles = new Border[3];
        private TextBlock[] _stepLabels = new TextBlock[3];
        private Border[] _stepConnectors = new Border[2];
        private Border[] _stepHitAreas = new Border[3];

        private Grid _view1;
        private Grid _view2;
        private Grid _view3;

        private Border _readinessBanner;
        private TextBlock _readinessTitle;
        private TextBlock _readinessSub;
        private ContentControl _readinessIconHost;
        private UniformGrid _diagCardsGrid;
        private Border _cleanupBanner;
        private TextBlock _cleanupDesc;

        private Border _cardNoUsb;
        private Border _cardUsb;
        private Border _radioNoUsb;
        private Border _radioUsb;
        private Ellipse _radioNoUsbDot;
        private Ellipse _radioUsbDot;
        private StackPanel _usbPickerPanel;
        private ComboBox _usbCombo;
        private TextBlock _isoPathTxt;
        private TextBlock _isoMetaTxt;
        private CheckBox _chkFastBoot;
        private Border _step2WarnBox;
        private TextBlock _step2WarnTxt;
        private Button _btnStart;

        private Border _progCard;
        private Ellipse _progDot;
        private TextBlock _progTitle;
        private TextBlock _progSub;
        private TextBlock _progPctTxt;
        private Border _progTrack;
        private Border _progFill;
        private Border _progShimmer;
        private TextBox _logBox;
        private Button _btnCopyLog;
        private Button _btnCancel;
        private Button _btnRebootNow;
        private Button _btnDoneBack;

        public MainWindow(string preIso, string preMode)
        {
            _preIso = preIso;
            _preMode = preMode;

            Title = "Instalar RanitaxOS";
            Width = 920;
            Height = 680;
            MinWidth = 820;
            MinHeight = 620;
            WindowStartupLocation = WindowStartupLocation.CenterScreen;
            Background = UiTheme.WindowBgBrush();
            Foreground = UiTheme.Br(UiTheme.ColFg);
            FontFamily = new FontFamily("Segoe UI");
            AllowDrop = true;

            UiTheme.ApplyDarkScrollBarResources(this);

            SourceInitialized += delegate
            {
                IntPtr hwnd = new WindowInteropHelper(this).Handle;
                NativeWin32.ApplyDarkTitleBar(hwnd);
            };
            Loaded += delegate { OnWindowLoaded(); };

            PreviewDragOver += OnWindowDragOver;
            PreviewDragLeave += OnWindowDragLeave;
            Drop += OnWindowDrop;

            Content = BuildRootUi();
        }

        private UIElement BuildRootUi()
        {
            Grid host = new Grid();

            _rootGrid = new Grid { Margin = new Thickness(28, 22, 28, 24) };
            _rootGrid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            _rootGrid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            _rootGrid.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });

            // 1) Encabezado
            DockPanel header = new DockPanel { Margin = new Thickness(0, 0, 0, 16) };

            StackPanel brand = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
            Grid emblemWrap = new Grid { Width = 58, Height = 58, Margin = new Thickness(0, 0, 12, 0) };
            _logoGlow = new Ellipse
            {
                Width = 58,
                Height = 58,
                Fill = UiTheme.MintGlowBrush(),
                Opacity = 0.45
            };
            _logoBox = new Border
            {
                Width = 52,
                Height = 52,
                Background = Brushes.Transparent,
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center
            };
            var bmp = App.LoadEmbeddedLogo();
            if (bmp != null)
            {
                Icon = bmp;
                Image logoImg = new Image { Source = bmp, Width = 52, Height = 52, Stretch = Stretch.Uniform };
                RenderOptions.SetBitmapScalingMode(logoImg, BitmapScalingMode.HighQuality);
                _logoBox.Child = logoImg;
            }
            emblemWrap.Children.Add(_logoGlow);
            emblemWrap.Children.Add(_logoBox);
            brand.Children.Add(emblemWrap);

            StackPanel titles = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            titles.Children.Add(new TextBlock
            {
                Text = "Instalar RanitaxOS",
                FontSize = 21,
                FontWeight = FontWeights.Bold,
                Foreground = UiTheme.Br(UiTheme.ColFgStrong)
            });
            titles.Children.Add(new TextBlock
            {
                Text = "Asistente nativo para Windows · arranque UEFI directo o USB en 1 clic",
                FontSize = 12,
                Foreground = UiTheme.Br(UiTheme.ColFgMuted),
                Margin = new Thickness(0, 2, 0, 0)
            });
            brand.Children.Add(titles);
            DockPanel.SetDock(brand, Dock.Left);
            header.Children.Add(brand);

            StackPanel headerPills = new StackPanel
            {
                Orientation = Orientation.Horizontal,
                VerticalAlignment = VerticalAlignment.Center,
                HorizontalAlignment = HorizontalAlignment.Right
            };

            bool isAdmin = NativeWin32.IsAdministrator();
            Color adminAccent = isAdmin ? UiTheme.ColPrimary : UiTheme.ColWarn;
            _adminPill = new Border
            {
                CornerRadius = new CornerRadius(13),
                Background = UiTheme.Br(UiTheme.Tint(adminAccent, 26)),
                BorderBrush = UiTheme.Br(UiTheme.Tint(adminAccent, 90)),
                BorderThickness = new Thickness(1),
                Padding = new Thickness(10, 5, 11, 5),
                Margin = new Thickness(0, 0, 8, 0),
                VerticalAlignment = VerticalAlignment.Center
            };
            StackPanel adminRow = new StackPanel { Orientation = Orientation.Horizontal };
            UIElement shieldIco = UiTheme.MakeIcon(UiTheme.IconShield, adminAccent, 13);
            FrameworkElement shieldFe = shieldIco as FrameworkElement;
            if (shieldFe != null) shieldFe.Margin = new Thickness(0, 0, 6, 0);
            adminRow.Children.Add(shieldIco);
            adminRow.Children.Add(new TextBlock
            {
                Text = isAdmin ? "Administrador" : "Sin elevar",
                FontSize = 11.5,
                FontWeight = FontWeights.SemiBold,
                Foreground = UiTheme.Br(adminAccent)
            });
            _adminPill.Child = adminRow;
            headerPills.Children.Add(_adminPill);

            Border diagPill = new Border
            {
                CornerRadius = new CornerRadius(13),
                Background = UiTheme.Br(UiTheme.ColSurface),
                BorderBrush = UiTheme.Br(UiTheme.ColBorder),
                BorderThickness = new Thickness(1),
                Padding = new Thickness(11, 5, 12, 5),
                VerticalAlignment = VerticalAlignment.Center
            };
            StackPanel diagRow = new StackPanel { Orientation = Orientation.Horizontal };
            _diagDot = new Ellipse
            {
                Width = 8,
                Height = 8,
                Fill = UiTheme.Br(UiTheme.ColPrimary),
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(0, 0, 7, 0)
            };
            _diagBadge = new TextBlock
            {
                Text = "Analizando tu PC…",
                FontSize = 11.5,
                FontWeight = FontWeights.SemiBold,
                Foreground = UiTheme.Br(UiTheme.ColFgMuted)
            };
            diagRow.Children.Add(_diagDot);
            diagRow.Children.Add(_diagBadge);
            diagPill.Child = diagRow;
            headerPills.Children.Add(diagPill);

            DockPanel.SetDock(headerPills, Dock.Right);
            header.Children.Add(headerPills);
            Grid.SetRow(header, 0);
            _rootGrid.Children.Add(header);

            // 2) Stepper conectado e interactivo
            Border stepperWrap = new Border
            {
                CornerRadius = new CornerRadius(12),
                Background = UiTheme.Br(UiTheme.Tint(UiTheme.ColSurface, 180)),
                BorderBrush = UiTheme.Br(UiTheme.ColBorder),
                BorderThickness = new Thickness(1),
                Padding = new Thickness(16, 10, 16, 10),
                Margin = new Thickness(0, 0, 0, 16)
            };
            Grid stepperGrid = new Grid();
            stepperGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            stepperGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            stepperGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            stepperGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            stepperGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            string[] labels = { "Tu PC", "Método e ISO", "Preparar" };
            for (int i = 0; i < 3; i++)
            {
                int idx = i;
                Border hit = new Border
                {
                    Background = Brushes.Transparent,
                    Cursor = i < 2 ? Cursors.Hand : Cursors.Arrow,
                    Padding = new Thickness(4, 2, 4, 2)
                };
                hit.MouseLeftButtonUp += delegate
                {
                    if (!_busy && idx < 2)
                        SwitchStep(idx);
                };

                StackPanel sp = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
                Border circle = new Border
                {
                    Width = 26,
                    Height = 26,
                    CornerRadius = new CornerRadius(13),
                    Background = UiTheme.MutableBr(UiTheme.ColSurfaceAlt),
                    BorderBrush = UiTheme.MutableBr(UiTheme.ColBorder),
                    BorderThickness = new Thickness(1),
                    Margin = new Thickness(0, 0, 9, 0),
                    Child = new TextBlock
                    {
                        Text = (i + 1).ToString(),
                        FontSize = 12,
                        FontWeight = FontWeights.Bold,
                        Foreground = UiTheme.Br(UiTheme.ColFgMuted),
                        HorizontalAlignment = HorizontalAlignment.Center,
                        VerticalAlignment = VerticalAlignment.Center
                    }
                };
                TextBlock lbl = new TextBlock
                {
                    Text = labels[i],
                    FontSize = 13,
                    FontWeight = FontWeights.SemiBold,
                    Foreground = UiTheme.Br(UiTheme.ColFgMuted),
                    VerticalAlignment = VerticalAlignment.Center
                };
                sp.Children.Add(circle);
                sp.Children.Add(lbl);
                hit.Child = sp;

                _stepCircles[i] = circle;
                _stepLabels[i] = lbl;
                _stepHitAreas[i] = hit;
                Grid.SetColumn(hit, i * 2);
                stepperGrid.Children.Add(hit);

                if (i < 2)
                {
                    Border line = new Border
                    {
                        Height = 2,
                        CornerRadius = new CornerRadius(1),
                        Background = UiTheme.MutableBr(UiTheme.ColBorder),
                        VerticalAlignment = VerticalAlignment.Center,
                        Margin = new Thickness(14, 0, 14, 0)
                    };
                    _stepConnectors[i] = line;
                    Grid.SetColumn(line, i * 2 + 1);
                    stepperGrid.Children.Add(line);
                }
            }
            stepperWrap.Child = stepperGrid;
            Grid.SetRow(stepperWrap, 1);
            _rootGrid.Children.Add(stepperWrap);

            // 3) Vistas
            _view1 = BuildView1();
            _view2 = BuildView2();
            _view3 = BuildView3();
            Grid.SetRow(_view1, 2);
            Grid.SetRow(_view2, 2);
            Grid.SetRow(_view3, 2);
            _rootGrid.Children.Add(_view1);
            _rootGrid.Children.Add(_view2);
            _rootGrid.Children.Add(_view3);

            // 4) Overlay de arrastrar y soltar .iso
            _dropOverlay = new Border
            {
                Visibility = Visibility.Collapsed,
                Background = UiTheme.Br(UiTheme.Tint(UiTheme.ColBgDeep, 225)),
                Padding = new Thickness(32)
            };
            Border dropBox = new Border
            {
                CornerRadius = new CornerRadius(18),
                Background = UiTheme.Br(UiTheme.Tint(UiTheme.ColPrimaryDeep, 210)),
                BorderBrush = UiTheme.Br(UiTheme.ColPrimary),
                BorderThickness = new Thickness(2),
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center,
                Padding = new Thickness(36, 28, 36, 28)
            };
            StackPanel dropSp = new StackPanel { HorizontalAlignment = HorizontalAlignment.Center };
            Border dropIcon = UiTheme.MakeIconBadge(UiTheme.IconIso, UiTheme.ColPrimary, 56, 28);
            dropIcon.HorizontalAlignment = HorizontalAlignment.Center;
            dropIcon.Margin = new Thickness(0, 0, 0, 14);
            dropSp.Children.Add(dropIcon);
            dropSp.Children.Add(new TextBlock
            {
                Text = "Suelta aquí tu imagen .iso de RanitaxOS",
                FontSize = 17,
                FontWeight = FontWeights.Bold,
                Foreground = UiTheme.Br(UiTheme.ColFgStrong),
                HorizontalAlignment = HorizontalAlignment.Center
            });
            dropSp.Children.Add(new TextBlock
            {
                Text = "Se seleccionará automáticamente en el paso «Método e ISO»",
                FontSize = 12.5,
                Foreground = UiTheme.Br(UiTheme.ColPrimary),
                HorizontalAlignment = HorizontalAlignment.Center,
                Margin = new Thickness(0, 6, 0, 0)
            });
            dropBox.Child = dropSp;
            _dropOverlay.Child = dropBox;

            host.Children.Add(_rootGrid);
            host.Children.Add(_dropOverlay);

            SwitchStep(0);
            return host;
        }

        private Grid BuildView1()
        {
            Grid g = new Grid();
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            g.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });

            // Banner resumen de estado
            _readinessBanner = new Border
            {
                CornerRadius = new CornerRadius(12),
                Background = UiTheme.MutableBr(UiTheme.ColSurface),
                BorderBrush = UiTheme.MutableBr(UiTheme.ColBorder),
                BorderThickness = new Thickness(1),
                Padding = new Thickness(14, 11, 14, 11),
                Margin = new Thickness(4, 0, 4, 10)
            };
            DockPanel rbDock = new DockPanel();
            _readinessIconHost = new ContentControl
            {
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(0, 0, 12, 0),
                Content = UiTheme.MakeIconBadge(UiTheme.IconChip, UiTheme.ColPrimary, 36, 18)
            };
            DockPanel.SetDock(_readinessIconHost, Dock.Left);
            rbDock.Children.Add(_readinessIconHost);

            StackPanel rbTxt = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            _readinessTitle = new TextBlock
            {
                Text = "Revisando hardware y arranque del equipo…",
                FontSize = 13.5,
                FontWeight = FontWeights.Bold,
                Foreground = UiTheme.Br(UiTheme.ColFgStrong)
            };
            _readinessSub = new TextBlock
            {
                Text = "Diagnóstico rápido en paralelo sin bloquear discos HDD ni LTSC.",
                FontSize = 12,
                Foreground = UiTheme.Br(UiTheme.ColFgMuted),
                Margin = new Thickness(0, 2, 0, 0)
            };
            rbTxt.Children.Add(_readinessTitle);
            rbTxt.Children.Add(_readinessSub);
            rbDock.Children.Add(rbTxt);
            _readinessBanner.Child = rbDock;
            Grid.SetRow(_readinessBanner, 0);
            g.Children.Add(_readinessBanner);

            _diagCardsGrid = new UniformGrid { Columns = 2, Rows = 3, VerticalAlignment = VerticalAlignment.Top };
            Grid.SetRow(_diagCardsGrid, 1);
            g.Children.Add(_diagCardsGrid);

            _cleanupBanner = new Border
            {
                Visibility = Visibility.Collapsed,
                CornerRadius = new CornerRadius(12),
                Background = UiTheme.Br(UiTheme.ColWarnBg),
                BorderBrush = UiTheme.Br(UiTheme.Tint(UiTheme.ColWarn, 140)),
                BorderThickness = new Thickness(1),
                Padding = new Thickness(14, 11, 14, 11),
                Margin = new Thickness(4, 8, 4, 4)
            };
            DockPanel cp = new DockPanel();
            UIElement warnBadge = UiTheme.MakeIconBadge(UiTheme.IconAlert, UiTheme.ColWarn, 34, 17);
            FrameworkElement warnFe = warnBadge as FrameworkElement;
            if (warnFe != null) warnFe.Margin = new Thickness(0, 0, 12, 0);
            DockPanel.SetDock(warnBadge, Dock.Left);
            cp.Children.Add(warnBadge);

            Button btnClean = UiTheme.MakeButton("Limpiar RANITAXBOOT", "warning", UiTheme.IconTrash);
            btnClean.Click += delegate { RunCleanup(); };
            DockPanel.SetDock(btnClean, Dock.Right);
            cp.Children.Add(btnClean);

            StackPanel ctxt = new StackPanel { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 12, 0) };
            ctxt.Children.Add(new TextBlock { Text = "Ya existe una partición temporal RANITAXBOOT", FontWeight = FontWeights.Bold, Foreground = UiTheme.Br(UiTheme.ColWarn) });
            _cleanupDesc = new TextBlock { Text = "Puedes recuperar los ~5,5 GB ocupados y borrar su entrada UEFI.", FontSize = 12, Foreground = UiTheme.Br(UiTheme.ColFgMuted), Margin = new Thickness(0, 2, 0, 0) };
            ctxt.Children.Add(_cleanupDesc);
            cp.Children.Add(ctxt);
            _cleanupBanner.Child = cp;
            Grid.SetRow(_cleanupBanner, 2);
            g.Children.Add(_cleanupBanner);

            DockPanel footer = new DockPanel { Margin = new Thickness(4, 12, 4, 0) };
            Button btnRe = UiTheme.MakeButton("Volver a analizar", "secondary", UiTheme.IconRefresh);
            btnRe.Click += delegate { RunDiagnosticsAsync(); };
            DockPanel.SetDock(btnRe, Dock.Left);
            footer.Children.Add(btnRe);

            Button btnNext = UiTheme.MakeButton("Continuar →", "primary", null);
            btnNext.MinWidth = 148;
            btnNext.HorizontalAlignment = HorizontalAlignment.Right;
            btnNext.Click += delegate { SwitchStep(1); };
            DockPanel.SetDock(btnNext, Dock.Right);
            footer.Children.Add(btnNext);
            Grid.SetRow(footer, 3);
            g.Children.Add(footer);

            return g;
        }

        private Grid BuildView2()
        {
            Grid g = new Grid();
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            g.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });

            // Selector de modo
            UniformGrid modes = new UniformGrid { Columns = 2, Margin = new Thickness(0, 0, 0, 12) };

            _cardNoUsb = MakeModeCard(
                "Instalar sin USB (en este PC)",
                "Reserva ~5,5 GB temporales desde C:, extrae la ISO y programa un único arranque UEFI (reversible).",
                UiTheme.IconBolt,
                "Recomendado",
                out _radioNoUsb,
                out _radioNoUsbDot,
                delegate { SelectMode("nousb"); },
                delegate(bool over) { _isNoUsbHovered = over; RefreshModeCardVisuals(); });
            _cardNoUsb.Margin = new Thickness(0, 0, 7, 0);

            _cardUsb = MakeModeCard(
                "Grabar en pendrive USB (1 clic)",
                "Escribe la imagen oficial directo al USB (UEFI y BIOS heredada) sin Ventoy ni Rufus.",
                UiTheme.IconUsb,
                null,
                out _radioUsb,
                out _radioUsbDot,
                delegate { SelectMode("usb"); },
                delegate(bool over) { _isUsbHovered = over; RefreshModeCardVisuals(); });
            _cardUsb.Margin = new Thickness(7, 0, 0, 0);

            modes.Children.Add(_cardNoUsb);
            modes.Children.Add(_cardUsb);
            Grid.SetRow(modes, 0);
            g.Children.Add(modes);

            // Panel USB (visible solo en modo USB)
            _usbPickerPanel = new StackPanel { Visibility = Visibility.Collapsed, Margin = new Thickness(0, 0, 0, 12) };
            Border usbBox = new Border
            {
                CornerRadius = new CornerRadius(12),
                Background = UiTheme.Br(UiTheme.ColSurface),
                BorderBrush = UiTheme.Br(UiTheme.ColBorder),
                BorderThickness = new Thickness(1),
                Padding = new Thickness(14)
            };
            DockPanel usbRow = new DockPanel();
            Button btnRefreshUsb = UiTheme.MakeButton("Actualizar", "secondary", UiTheme.IconRefresh);
            btnRefreshUsb.VerticalAlignment = VerticalAlignment.Bottom;
            btnRefreshUsb.Click += delegate { RefreshUsbList(); };
            DockPanel.SetDock(btnRefreshUsb, Dock.Right);
            usbRow.Children.Add(btnRefreshUsb);

            StackPanel usbLeft = new StackPanel { Margin = new Thickness(0, 0, 12, 0) };
            usbLeft.Children.Add(new TextBlock
            {
                Text = "Pendrive de destino (se borrará todo su contenido)",
                FontWeight = FontWeights.SemiBold,
                FontSize = 12.5,
                Foreground = UiTheme.Br(UiTheme.ColFgStrong),
                Margin = new Thickness(0, 0, 0, 6)
            });
            _usbCombo = new ComboBox
            {
                Height = 38,
                FontSize = 13,
                Padding = new Thickness(8, 4, 8, 4)
            };
            UiTheme.ApplyDarkComboBoxStyle(_usbCombo);
            _usbCombo.SelectionChanged += delegate { UpdateStep2Summary(); };
            usbLeft.Children.Add(_usbCombo);
            usbRow.Children.Add(usbLeft);
            usbBox.Child = usbRow;
            _usbPickerPanel.Children.Add(usbBox);
            Grid.SetRow(_usbPickerPanel, 1);
            g.Children.Add(_usbPickerPanel);

            // Selector de ISO
            Border isoCard = new Border
            {
                CornerRadius = new CornerRadius(12),
                Background = UiTheme.Br(UiTheme.ColSurface),
                BorderBrush = UiTheme.Br(UiTheme.ColBorder),
                BorderThickness = new Thickness(1),
                Padding = new Thickness(15),
                Margin = new Thickness(0, 0, 0, 12)
            };
            DockPanel isoRow = new DockPanel();
            UIElement isoBadge = UiTheme.MakeIconBadge(UiTheme.IconIso, UiTheme.ColInfo, 40, 20);
            FrameworkElement isoFe = isoBadge as FrameworkElement;
            if (isoFe != null) isoFe.Margin = new Thickness(0, 0, 14, 0);
            DockPanel.SetDock(isoBadge, Dock.Left);
            isoRow.Children.Add(isoBadge);

            StackPanel isoBtns = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
            Button btnSha = UiTheme.MakeButton("Verificar SHA-256", "ghost", UiTheme.IconShield);
            btnSha.Margin = new Thickness(0, 0, 8, 0);
            btnSha.Click += delegate { VerifySelectedIsoShaAsync(); };
            Button btnPickIso = UiTheme.MakeButton("Elegir .iso…", "secondary", UiTheme.IconFolder);
            btnPickIso.Click += delegate { PickIsoFile(); };
            isoBtns.Children.Add(btnSha);
            isoBtns.Children.Add(btnPickIso);
            DockPanel.SetDock(isoBtns, Dock.Right);
            isoRow.Children.Add(isoBtns);

            StackPanel isoLeft = new StackPanel { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 12, 0) };
            isoLeft.Children.Add(new TextBlock { Text = "Imagen oficial de RanitaxOS (.iso)", FontWeight = FontWeights.Bold, FontSize = 13.5, Foreground = UiTheme.Br(UiTheme.ColFgStrong) });
            _isoPathTxt = new TextBlock { Text = "Ninguna seleccionada — elige o arrastra ranitaxos-*.iso aquí", FontSize = 12, Foreground = UiTheme.Br(UiTheme.ColFgMuted), Margin = new Thickness(0, 3, 0, 0), TextTrimming = TextTrimming.CharacterEllipsis };
            _isoMetaTxt = new TextBlock { Text = "También puedes arrastrar y soltar el archivo .iso en esta ventana.", FontSize = 11.5, Foreground = UiTheme.Br(UiTheme.ColInfo), Margin = new Thickness(0, 2, 0, 0), TextTrimming = TextTrimming.CharacterEllipsis };
            isoLeft.Children.Add(_isoPathTxt);
            isoLeft.Children.Add(_isoMetaTxt);
            isoRow.Children.Add(isoLeft);
            isoCard.Child = isoRow;
            Grid.SetRow(isoCard, 2);
            g.Children.Add(isoCard);

            // Opciones y caja de advertencia
            StackPanel opts = new StackPanel { VerticalAlignment = VerticalAlignment.Top };
            _chkFastBoot = new CheckBox
            {
                Content = "Desactivar Inicio rápido de Windows temporalmente (se restaura al limpiar RANITAXBOOT)",
                IsChecked = true,
                Foreground = UiTheme.Br(UiTheme.ColFg),
                FontSize = 13,
                Margin = new Thickness(2, 2, 0, 10)
            };
            UiTheme.ApplyDarkCheckBoxStyle(_chkFastBoot);
            opts.Children.Add(_chkFastBoot);

            _step2WarnBox = new Border
            {
                Visibility = Visibility.Collapsed,
                CornerRadius = new CornerRadius(10),
                Background = UiTheme.Br(UiTheme.ColWarnBg),
                BorderBrush = UiTheme.Br(UiTheme.ColWarn),
                BorderThickness = new Thickness(3, 1, 1, 1),
                Padding = new Thickness(12, 10, 12, 10)
            };
            DockPanel warnDock = new DockPanel();
            UIElement wIco = UiTheme.MakeIcon(UiTheme.IconAlert, UiTheme.ColWarn, 16);
            FrameworkElement wFe = wIco as FrameworkElement;
            if (wFe != null)
            {
                wFe.VerticalAlignment = VerticalAlignment.Top;
                wFe.Margin = new Thickness(0, 2, 10, 0);
            }
            DockPanel.SetDock(wIco, Dock.Left);
            warnDock.Children.Add(wIco);
            _step2WarnTxt = new TextBlock
            {
                Text = "",
                Foreground = UiTheme.Br(UiTheme.ColWarn),
                FontSize = 12,
                TextWrapping = TextWrapping.Wrap,
                LineHeight = 18
            };
            warnDock.Children.Add(_step2WarnTxt);
            _step2WarnBox.Child = warnDock;
            opts.Children.Add(_step2WarnBox);

            Grid.SetRow(opts, 3);
            g.Children.Add(opts);

            // Pie paso 2
            DockPanel footer = new DockPanel { Margin = new Thickness(0, 12, 0, 0) };
            Button btnBack = UiTheme.MakeButton("← Atrás", "secondary", null);
            btnBack.Click += delegate { SwitchStep(0); };
            DockPanel.SetDock(btnBack, Dock.Left);
            footer.Children.Add(btnBack);

            _btnStart = UiTheme.MakeButton("Preparar instalación sin USB", "primary", UiTheme.IconBolt);
            _btnStart.HorizontalAlignment = HorizontalAlignment.Right;
            _btnStart.Click += delegate { StartExecution(); };
            DockPanel.SetDock(_btnStart, Dock.Right);
            footer.Children.Add(_btnStart);
            Grid.SetRow(footer, 4);
            g.Children.Add(footer);

            return g;
        }

        private Grid BuildView3()
        {
            Grid g = new Grid();
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            g.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });

            _progCard = new Border
            {
                CornerRadius = new CornerRadius(14),
                Background = UiTheme.MutableBr(UiTheme.ColSurface),
                BorderBrush = UiTheme.MutableBr(UiTheme.ColBorder),
                BorderThickness = new Thickness(1),
                Padding = new Thickness(18, 16, 18, 18),
                Margin = new Thickness(0, 0, 0, 12)
            };
            StackPanel ps = new StackPanel();

            DockPanel titleRow = new DockPanel();
            _progPctTxt = new TextBlock
            {
                Text = "0 %",
                FontSize = 20,
                FontWeight = FontWeights.Bold,
                Foreground = UiTheme.Br(UiTheme.ColPrimary),
                VerticalAlignment = VerticalAlignment.Center
            };
            DockPanel.SetDock(_progPctTxt, Dock.Right);
            titleRow.Children.Add(_progPctTxt);

            StackPanel titleLeft = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
            _progDot = new Ellipse
            {
                Width = 10,
                Height = 10,
                Fill = UiTheme.Br(UiTheme.ColPrimary),
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(0, 0, 10, 0)
            };
            _progTitle = new TextBlock
            {
                Text = "Listo para comenzar",
                FontSize = 16,
                FontWeight = FontWeights.Bold,
                Foreground = UiTheme.Br(UiTheme.ColFgStrong),
                VerticalAlignment = VerticalAlignment.Center
            };
            titleLeft.Children.Add(_progDot);
            titleLeft.Children.Add(_progTitle);
            titleRow.Children.Add(titleLeft);
            ps.Children.Add(titleRow);

            _progSub = new TextBlock
            {
                Text = "",
                FontSize = 12.5,
                Foreground = UiTheme.Br(UiTheme.ColFgMuted),
                Margin = new Thickness(0, 4, 0, 14),
                TextWrapping = TextWrapping.Wrap
            };
            ps.Children.Add(_progSub);

            // Barra de progreso pill personalizada con shimmer animado
            _progTrack = new Border
            {
                Height = 14,
                CornerRadius = new CornerRadius(7),
                Background = UiTheme.Br(UiTheme.ColBgDeep),
                BorderBrush = UiTheme.Br(UiTheme.ColBorder),
                BorderThickness = new Thickness(1),
                ClipToBounds = true
            };
            Grid barGrid = new Grid { ClipToBounds = true };
            _progFill = new Border
            {
                Height = 12,
                Width = 0,
                CornerRadius = new CornerRadius(6),
                HorizontalAlignment = HorizontalAlignment.Left,
                Background = UiTheme.ProgressFillBrush()
            };
            LinearGradientBrush shimmerBrush = new LinearGradientBrush();
            shimmerBrush.StartPoint = new Point(0, 0.5);
            shimmerBrush.EndPoint = new Point(1, 0.5);
            shimmerBrush.GradientStops.Add(new GradientStop(Color.FromArgb(0, 255, 255, 255), 0.0));
            shimmerBrush.GradientStops.Add(new GradientStop(Color.FromArgb(85, 255, 255, 255), 0.5));
            shimmerBrush.GradientStops.Add(new GradientStop(Color.FromArgb(0, 255, 255, 255), 1.0));
            shimmerBrush.Freeze();
            _progShimmer = new Border
            {
                Width = 110,
                Height = 12,
                HorizontalAlignment = HorizontalAlignment.Left,
                Background = shimmerBrush,
                Visibility = Visibility.Collapsed,
                RenderTransform = new TranslateTransform(-120, 0)
            };
            barGrid.Children.Add(_progFill);
            barGrid.Children.Add(_progShimmer);
            _progTrack.Child = barGrid;
            _progTrack.SizeChanged += delegate { UpdateProgressBar(_lastPct, false); };
            ps.Children.Add(_progTrack);

            _progCard.Child = ps;
            Grid.SetRow(_progCard, 0);
            g.Children.Add(_progCard);

            // Caja de registro estilo terminal
            Border logFrame = new Border
            {
                CornerRadius = new CornerRadius(12),
                Background = UiTheme.Br(UiTheme.ColBgDeep),
                BorderBrush = UiTheme.Br(UiTheme.ColBorder),
                BorderThickness = new Thickness(1)
            };
            Grid logGrid = new Grid();
            logGrid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            logGrid.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });

            Border logHeader = new Border
            {
                Background = UiTheme.Br(UiTheme.Tint(UiTheme.ColSurface, 140)),
                BorderBrush = UiTheme.Br(UiTheme.ColBorder),
                BorderThickness = new Thickness(0, 0, 0, 1),
                CornerRadius = new CornerRadius(12, 12, 0, 0),
                Padding = new Thickness(12, 6, 8, 6)
            };
            DockPanel lhDock = new DockPanel();
            _btnCopyLog = UiTheme.MakeButton("Copiar registro", "ghost", UiTheme.IconCopy);
            _btnCopyLog.MinHeight = 28;
            _btnCopyLog.Padding = new Thickness(10, 4, 10, 4);
            _btnCopyLog.FontSize = 11.5;
            _btnCopyLog.Click += delegate { CopyLogToClipboard(); };
            DockPanel.SetDock(_btnCopyLog, Dock.Right);
            lhDock.Children.Add(_btnCopyLog);
            lhDock.Children.Add(new TextBlock
            {
                Text = "REGISTRO EN VIVO",
                FontSize = 11,
                FontWeight = FontWeights.Bold,
                Foreground = UiTheme.Br(UiTheme.ColFgMuted),
                VerticalAlignment = VerticalAlignment.Center
            });
            logHeader.Child = lhDock;
            Grid.SetRow(logHeader, 0);
            logGrid.Children.Add(logHeader);

            _logBox = new TextBox
            {
                IsReadOnly = true,
                VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
                TextWrapping = TextWrapping.Wrap,
                Background = Brushes.Transparent,
                Foreground = UiTheme.Br(UiTheme.ColFgMuted),
                BorderThickness = new Thickness(0),
                Padding = new Thickness(14, 10, 14, 10),
                FontFamily = new FontFamily("Consolas"),
                FontSize = 12
            };
            Grid.SetRow(_logBox, 1);
            logGrid.Children.Add(_logBox);
            logFrame.Child = logGrid;
            Grid.SetRow(logFrame, 1);
            g.Children.Add(logFrame);

            DockPanel footer = new DockPanel { Margin = new Thickness(0, 12, 0, 0) };
            _btnCancel = UiTheme.MakeButton("Cancelar", "secondary", null);
            _btnCancel.Click += delegate { if (_cts != null) _cts.Cancel(); };
            DockPanel.SetDock(_btnCancel, Dock.Left);
            footer.Children.Add(_btnCancel);

            StackPanel rightDone = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right };
            _btnDoneBack = UiTheme.MakeButton("Volver", "secondary", null);
            _btnDoneBack.Visibility = Visibility.Collapsed;
            _btnDoneBack.Margin = new Thickness(0, 0, 8, 0);
            _btnDoneBack.Click += delegate { SwitchStep(1); };
            _btnRebootNow = UiTheme.MakeButton("Reiniciar ahora para instalar", "primary", UiTheme.IconPower);
            _btnRebootNow.Visibility = Visibility.Collapsed;
            _btnRebootNow.Click += delegate
            {
                MessageBoxResult r = MessageBox.Show(
                    "Windows se reiniciará ahora y abrirá directamente el menú de arranque de RanitaxOS.\n\n¿Guardar y reiniciar?",
                    "Reiniciar ahora",
                    MessageBoxButton.YesNo,
                    MessageBoxImage.Question);
                if (r == MessageBoxResult.Yes)
                {
                    Process.Start(new ProcessStartInfo { FileName = "shutdown.exe", Arguments = "/r /t 2", UseShellExecute = false, CreateNoWindow = true });
                    Close();
                }
            };
            rightDone.Children.Add(_btnDoneBack);
            rightDone.Children.Add(_btnRebootNow);
            DockPanel.SetDock(rightDone, Dock.Right);
            footer.Children.Add(rightDone);
            Grid.SetRow(footer, 2);
            g.Children.Add(footer);

            return g;
        }

        private Border MakeModeCard(
            string title,
            string desc,
            string iconData,
            string badgeText,
            out Border radioOuter,
            out Ellipse radioDot,
            RoutedEventHandler onClick,
            Action<bool> onHover)
        {
            Border card = new Border
            {
                CornerRadius = new CornerRadius(14),
                Background = UiTheme.MutableBr(UiTheme.ColSurface),
                BorderBrush = UiTheme.MutableBr(UiTheme.ColBorder),
                BorderThickness = new Thickness(1.6),
                Padding = new Thickness(16),
                Cursor = Cursors.Hand
            };

            DockPanel layout = new DockPanel();
            Border iconBadge = UiTheme.MakeIconBadge(iconData, UiTheme.ColPrimary, 40, 20);
            iconBadge.VerticalAlignment = VerticalAlignment.Top;
            iconBadge.Margin = new Thickness(0, 2, 13, 0);
            DockPanel.SetDock(iconBadge, Dock.Left);
            layout.Children.Add(iconBadge);

            StackPanel body = new StackPanel();
            DockPanel topRow = new DockPanel();

            radioOuter = new Border
            {
                Width = 18,
                Height = 18,
                CornerRadius = new CornerRadius(9),
                Background = UiTheme.Br(UiTheme.ColBgDeep),
                BorderBrush = UiTheme.MutableBr(UiTheme.ColBorderHi),
                BorderThickness = new Thickness(1.5),
                VerticalAlignment = VerticalAlignment.Center
            };
            radioDot = new Ellipse
            {
                Width = 8,
                Height = 8,
                Fill = UiTheme.Br(UiTheme.ColPrimary),
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center,
                Visibility = Visibility.Collapsed
            };
            radioOuter.Child = radioDot;
            DockPanel.SetDock(radioOuter, Dock.Right);
            topRow.Children.Add(radioOuter);

            StackPanel titleWrap = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
            titleWrap.Children.Add(new TextBlock
            {
                Text = title,
                FontSize = 14.5,
                FontWeight = FontWeights.Bold,
                Foreground = UiTheme.Br(UiTheme.ColFgStrong),
                VerticalAlignment = VerticalAlignment.Center
            });
            if (!string.IsNullOrEmpty(badgeText))
            {
                Border recPill = new Border
                {
                    CornerRadius = new CornerRadius(10),
                    Background = UiTheme.Br(UiTheme.Tint(UiTheme.ColPrimary, 36)),
                    BorderBrush = UiTheme.Br(UiTheme.Tint(UiTheme.ColPrimary, 95)),
                    BorderThickness = new Thickness(1),
                    Padding = new Thickness(7, 2, 7, 2),
                    Margin = new Thickness(8, 0, 0, 0),
                    VerticalAlignment = VerticalAlignment.Center,
                    Child = new TextBlock
                    {
                        Text = badgeText,
                        FontSize = 10.5,
                        FontWeight = FontWeights.SemiBold,
                        Foreground = UiTheme.Br(UiTheme.ColPrimary)
                    }
                };
                titleWrap.Children.Add(recPill);
            }
            topRow.Children.Add(titleWrap);
            body.Children.Add(topRow);

            body.Children.Add(new TextBlock
            {
                Text = desc,
                FontSize = 12,
                Foreground = UiTheme.Br(UiTheme.ColFgMuted),
                TextWrapping = TextWrapping.Wrap,
                LineHeight = 17,
                Margin = new Thickness(0, 6, 0, 0)
            });

            layout.Children.Add(body);
            card.Child = layout;
            card.MouseLeftButtonUp += delegate(object s, MouseButtonEventArgs e) { onClick(s, e); };
            card.MouseEnter += delegate { onHover(true); };
            card.MouseLeave += delegate { onHover(false); };
            return card;
        }

        private static void SetOrAnimateBorder(Border b, Color target, int ms, bool animate)
        {
            if (b == null) return;
            if (!animate)
            {
                b.BorderBrush = UiTheme.MutableBr(target);
                return;
            }
            UiAnim.AnimateBorder(b, target, ms);
        }

        private static void SetOrAnimateBackground(Border b, Color target, int ms, bool animate)
        {
            if (b == null) return;
            if (!animate)
            {
                b.Background = UiTheme.MutableBr(target);
                return;
            }
            UiAnim.AnimateBackground(b, target, ms);
        }

        private void RefreshModeCardVisuals()
        {
            bool noUsb = _selectedMode == "nousb";
            bool anim = IsLoaded;
            SetOrAnimateBorder(_cardNoUsb, noUsb ? UiTheme.ColPrimary : (_isNoUsbHovered ? UiTheme.ColBorderHi : UiTheme.ColBorder), 150, anim);
            SetOrAnimateBackground(_cardNoUsb, noUsb ? UiTheme.ColPrimaryDeep : (_isNoUsbHovered ? UiTheme.ColSurfaceHover : UiTheme.ColSurface), 150, anim);
            SetOrAnimateBorder(_radioNoUsb, noUsb ? UiTheme.ColPrimary : UiTheme.ColBorderHi, 150, anim);
            _radioNoUsbDot.Visibility = noUsb ? Visibility.Visible : Visibility.Collapsed;

            SetOrAnimateBorder(_cardUsb, !noUsb ? UiTheme.ColPrimary : (_isUsbHovered ? UiTheme.ColBorderHi : UiTheme.ColBorder), 150, anim);
            SetOrAnimateBackground(_cardUsb, !noUsb ? UiTheme.ColPrimaryDeep : (_isUsbHovered ? UiTheme.ColSurfaceHover : UiTheme.ColSurface), 150, anim);
            SetOrAnimateBorder(_radioUsb, !noUsb ? UiTheme.ColPrimary : UiTheme.ColBorderHi, 150, anim);
            _radioUsbDot.Visibility = !noUsb ? Visibility.Visible : Visibility.Collapsed;
        }

        public void SwitchStep(int step)
        {
            int prev = _currentStep;
            _currentStep = step;
            bool anim = IsLoaded;

            _view1.Visibility = step == 0 ? Visibility.Visible : Visibility.Collapsed;
            _view2.Visibility = step == 1 ? Visibility.Visible : Visibility.Collapsed;
            _view3.Visibility = step == 2 ? Visibility.Visible : Visibility.Collapsed;

            for (int i = 0; i < 3; i++)
            {
                bool active = i == step;
                bool done = i < step;

                Color circleBg = active ? UiTheme.ColPrimary : (done ? UiTheme.ColPrimaryDeep : UiTheme.ColSurfaceAlt);
                Color circleBorder = (active || done) ? UiTheme.ColPrimary : UiTheme.ColBorder;
                SetOrAnimateBackground(_stepCircles[i], circleBg, 180, anim);
                SetOrAnimateBorder(_stepCircles[i], circleBorder, 180, anim);

                if (done)
                {
                    _stepCircles[i].Child = UiTheme.MakeIcon(UiTheme.IconCheck, UiTheme.ColPrimary, 14);
                }
                else
                {
                    _stepCircles[i].Child = new TextBlock
                    {
                        Text = (i + 1).ToString(),
                        FontSize = 12,
                        FontWeight = FontWeights.Bold,
                        Foreground = UiTheme.Br(active ? UiTheme.ColBgDeep : UiTheme.ColFgMuted),
                        HorizontalAlignment = HorizontalAlignment.Center,
                        VerticalAlignment = VerticalAlignment.Center
                    };
                }

                _stepLabels[i].Foreground = UiTheme.Br(active ? UiTheme.ColFgStrong : (done ? UiTheme.ColPrimary : UiTheme.ColFgMuted));
                _stepLabels[i].FontWeight = active ? FontWeights.Bold : FontWeights.SemiBold;
            }

            for (int c = 0; c < 2; c++)
                SetOrAnimateBackground(_stepConnectors[c], c < step ? UiTheme.ColPrimary : UiTheme.ColBorder, 220, anim);

            if (anim && prev >= 0 && prev != step)
            {
                UIElement target = step == 0 ? (UIElement)_view1 : (step == 1 ? (UIElement)_view2 : _view3);
                double fromX = step > prev ? 28.0 : -28.0;
                UiAnim.FadeSlideIn(target, fromX, 0, 240, 0);
                UiAnim.FrogHop(_logoBox);
            }
        }

        private void OnWindowLoaded()
        {
            UiAnim.StartPulse(_logoGlow, 0.28, 0.72, 2.6);
            UiAnim.FadeSlideIn(_rootGrid, 0, 14, 280, 0);

            AutoDetectIso();
            if (!string.IsNullOrEmpty(_preMode))
                SelectMode(_preMode);
            else
                SelectMode("nousb");

            RunDiagnosticsAsync();
        }

        private async void RunDiagnosticsAsync()
        {
            _diagBadge.Text = "Analizando tu PC…";
            _diagBadge.Foreground = UiTheme.Br(UiTheme.ColFgMuted);
            _diagDot.Fill = UiTheme.Br(UiTheme.ColWarn);
            UiAnim.StartPulse(_diagDot, 0.35, 1.0, 0.7);

            PcDiagnostics d = await NativeWin32.RunDiagnosticCheckAsync();
            ApplyDiagnostics(d);

            if (ResumeAfterReboot && !_resumeHandled && !_busy)
            {
                _resumeHandled = true;
                UpdateStep2Summary();
                if (_btnStart.IsEnabled)
                {
                    SwitchStep(1);
                    StartExecution();
                }
                else
                {
                    await IsoOps.RestoreFreedUpSettingsAsync(AppendLog);
                    SwitchStep(1);
                    bool isoMissing = string.IsNullOrEmpty(_selectedIsoPath) || !File.Exists(_selectedIsoPath);
                    MessageBox.Show(
                        (isoMissing
                            ? "No se encontró la ISO de RanitaxOS" + (string.IsNullOrEmpty(_preIso) ? "" : " en:\n" + _preIso) + "\n\nElige la ISO de nuevo y pulsa «Preparar instalación sin USB»."
                            : "No se pudo continuar la preparación tras el reinicio: revisa los avisos de esta pantalla.") +
                        "\n\nLa hibernación y la memoria virtual se dejaron como estaban.",
                        "Continuar instalación",
                        MessageBoxButton.OK,
                        MessageBoxImage.Warning);
                }
            }
        }

        public bool ResumeAfterReboot;
        private bool _resumeHandled;
        private bool _resumeConfirmUsed;

        private bool AskAutoFreeUp(ShrinkSpaceException sx)
        {
            MessageBoxResult r = MessageBox.Show(
                string.Format(
                    "Windows solo puede quitarle {0} MB a C: y hacen falta {1} MB.\n" +
                    "No es falta de espacio: hay archivos de sistema fijos cerca del final del disco.\n\n" +
                    "El asistente puede arreglarlo solo:\n\n" +
                    "• Apagar la hibernación (se vuelve a activar al terminar).\n" +
                    "• Borrar los puntos de restauración de C: (no se pueden recuperar).\n" +
                    "• Si aún no alcanza, desactivar un rato la memoria virtual de C: y reiniciar el PC. " +
                    "Tras el reinicio el asistente se abre solo y sigue; la memoria virtual se reactiva al terminar.\n\n" +
                    "Tus archivos personales no se tocan. Guarda tu trabajo abierto por si hace falta reiniciar.\n\n" +
                    "¿Dejar que el asistente lo arregle?",
                    sx.AvailableMb, IsoOps.RequiredShrinkMb),
                "Liberar espacio en C:",
                MessageBoxButton.YesNo,
                MessageBoxImage.Warning);
            return r == MessageBoxResult.Yes;
        }

        private static string FinalShrinkError(long availableMb)
        {
            return "Aun después de liberar la hibernación, los puntos de restauración y la memoria virtual, Windows solo puede quitarle " +
                   availableMb + " MB a C: (hacen falta " + IsoOps.RequiredShrinkMb + " MB). Lo más probable es que la tabla de archivos de NTFS (MFT) " +
                   "esté al final del disco y Windows no la puede mover. Usa el modo «Grabar en pendrive USB». " +
                   "La hibernación y la memoria virtual se dejaron como estaban.";
        }

        public void ApplyDiagnostics(PcDiagnostics d)
        {
            if (d == null) return;
            _diag = d;

            UiAnim.StopPulse(_diagDot, 1.0);
            _diagDot.Fill = UiTheme.Br(UiTheme.ColPrimary);
            _diagBadge.Text = string.Format("PC verificado en {0} ms", d.CheckDurationMs);
            _diagBadge.Foreground = UiTheme.Br(UiTheme.ColPrimary);

            // Banner de aptitud global
            bool noUsbBlocked = d.FirmwareType != "UEFI" || d.BitLockerState == "Activo" || d.SecureBootEnabled == true || d.CDriveFreeGb < 12 || d.HasTempPartition;
            Color rbAccent = d.RamGb < 3.8 ? UiTheme.ColErr : (noUsbBlocked ? UiTheme.ColWarn : UiTheme.ColPrimary);
            SetOrAnimateBackground(_readinessBanner, UiTheme.Tint(rbAccent, 22), 200, IsLoaded);
            SetOrAnimateBorder(_readinessBanner, UiTheme.Tint(rbAccent, 95), 200, IsLoaded);
            _readinessIconHost.Content = UiTheme.MakeIconBadge(noUsbBlocked ? UiTheme.IconUsb : UiTheme.IconCheck, rbAccent, 36, 18);

            if (d.RamGb < 3.8)
            {
                _readinessTitle.Text = "Memoria RAM por debajo del mínimo recomendado (4 GB)";
                _readinessSub.Text = "RanitaxOS funciona mejor desde 4 GB de RAM; puedes preparar un pendrive USB para probar primero en vivo.";
            }
            else if (!noUsbBlocked)
            {
                _readinessTitle.Text = "Tu PC está listo para instalar RanitaxOS sin USB o con pendrive";
                _readinessSub.Text = string.Format("UEFI verificado, {0:0.0} GB libres en C: y sin bloqueos de cifrado ni Secure Boot.", d.CDriveFreeGb);
            }
            else if (d.HasTempPartition)
            {
                _readinessTitle.Text = "Ya preparaste el arranque sin USB (RANITAXBOOT en " + d.TempDriveLetter + ":)";
                _readinessSub.Text = "Reinicia para entrar al instalador, o límpiala abajo antes de volver a prepararla.";
            }
            else if (d.SecureBootEnabled == true)
            {
                _readinessTitle.Text = "Secure Boot activo — usa pendrive USB o desactívalo en BIOS/UEFI";
                _readinessSub.Text = "El arranque único sin USB fallaría con Secure Boot activo. Tras instalar podrás reactivarlo con sbctl.";
            }
            else
            {
                _readinessTitle.Text = "Modo pendrive USB recomendado para este equipo";
                _readinessSub.Text = "Algunos requisitos del modo directo sin USB no están disponibles; grabar un USB funciona en UEFI y BIOS.";
            }

            _diagCardsGrid.Children.Clear();
            Border[] cards = new Border[]
            {
                MakeDiagCard(UiTheme.IconRam, "Memoria RAM", string.Format("{0:0.0} GB (64 bits)", d.RamGb), d.RamGb >= 3.8 ? UiTheme.ColPrimary : UiTheme.ColErr, d.RamGb >= 3.8 ? "Apta para RanitaxOS" : "Mínimo recomendado: 4 GB"),
                MakeDiagCard(UiTheme.IconDisk, "Espacio libre en C:", string.Format("{0:0.0} GB libres de {1:0.0} GB", d.CDriveFreeGb, d.CDriveTotalGb), d.CDriveFreeGb >= 12 ? UiTheme.ColPrimary : UiTheme.ColWarn, d.CDriveFreeGb >= 12 ? "Suficiente para arranque sin USB o USB" : "Se recomiendan 12+ GB libres para sin USB"),
                MakeDiagCard(UiTheme.IconChip, "Firmware de arranque", d.FirmwareType, d.FirmwareType == "UEFI" ? UiTheme.ColPrimary : UiTheme.ColWarn, d.FirmwareType == "UEFI" ? "Compatible con instalación directa sin USB" : "PC en BIOS: usa pendrive USB"),
                MakeDiagCard(UiTheme.IconShield, "Secure Boot", d.SecureBootEnabled.HasValue ? (d.SecureBootEnabled.Value ? "Activo" : "Desactivado") : "No aplica", d.SecureBootEnabled == true ? UiTheme.ColErr : UiTheme.ColPrimary, d.SecureBootEnabled == true ? "Bloquea el modo sin USB: desactívalo en BIOS/UEFI" : "Listo para arrancar el instalador"),
                MakeDiagCard(UiTheme.IconLock, "BitLocker en C:", d.BitLockerState, d.BitLockerState == "Activo" ? UiTheme.ColErr : UiTheme.ColPrimary, d.BitLockerState == "Activo" ? "Suspéndelo antes de achicar C:" : "Sin bloqueo de cifrado"),
                MakeDiagCard(UiTheme.IconBolt, "Inicio rápido (hiberboot)", d.FastStartupEnabled ? "Activo" : "Apagado", d.FastStartupEnabled ? UiTheme.ColWarn : UiTheme.ColPrimary, d.FastStartupEnabled ? "Se desactiva y restaura automáticamente" : "NTFS limpio para Linux")
            };

            for (int i = 0; i < cards.Length; i++)
            {
                _diagCardsGrid.Children.Add(cards[i]);
                if (IsLoaded)
                    UiAnim.FadeSlideIn(cards[i], 0, 12, 220, i * 45);
            }

            _cleanupBanner.Visibility = d.HasTempPartition ? Visibility.Visible : Visibility.Collapsed;
            if (d.HasTempPartition)
                _cleanupDesc.Text = string.Format("Detectada en {0}: — Puedes recuperar los ~5,5 GB ocupados y borrar su arranque UEFI.", d.TempDriveLetter);

            PopulateUsbCombo(d.UsbDrives);

            if (string.IsNullOrEmpty(_preMode) && (d.FirmwareType != "UEFI" || d.BitLockerState == "Activo" || d.SecureBootEnabled == true))
                SelectMode("usb");
            else
                UpdateStep2Summary();

            if (IsLoaded)
                UiAnim.FrogHop(_logoBox);
        }

        private Border MakeDiagCard(string iconData, string title, string value, Color accent, string hint)
        {
            Border b = new Border
            {
                CornerRadius = new CornerRadius(12),
                Background = UiTheme.MutableBr(UiTheme.ColSurface),
                BorderBrush = UiTheme.MutableBr(UiTheme.ColBorder),
                BorderThickness = new Thickness(1),
                Padding = new Thickness(13, 12, 13, 12),
                Margin = new Thickness(4)
            };

            b.MouseEnter += delegate
            {
                UiAnim.AnimateBackground(b, UiTheme.ColSurfaceHover, 140);
                UiAnim.AnimateBorder(b, UiTheme.Tint(accent, 140), 140);
            };
            b.MouseLeave += delegate
            {
                UiAnim.AnimateBackground(b, UiTheme.ColSurface, 160);
                UiAnim.AnimateBorder(b, UiTheme.ColBorder, 160);
            };

            DockPanel row = new DockPanel();
            Border iconBadge = UiTheme.MakeIconBadge(iconData, accent, 38, 18);
            iconBadge.Margin = new Thickness(0, 0, 12, 0);
            DockPanel.SetDock(iconBadge, Dock.Left);
            row.Children.Add(iconBadge);

            StackPanel sp = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            DockPanel top = new DockPanel();
            Border dot = new Border
            {
                Width = 8,
                Height = 8,
                CornerRadius = new CornerRadius(4),
                Background = UiTheme.Br(accent),
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(6, 0, 0, 0)
            };
            DockPanel.SetDock(dot, Dock.Right);
            top.Children.Add(dot);
            top.Children.Add(new TextBlock { Text = title, FontSize = 11.5, Foreground = UiTheme.Br(UiTheme.ColFgMuted) });
            sp.Children.Add(top);
            sp.Children.Add(new TextBlock { Text = value, FontSize = 15, FontWeight = FontWeights.Bold, Foreground = UiTheme.Br(UiTheme.ColFgStrong), Margin = new Thickness(0, 2, 0, 2) });
            sp.Children.Add(new TextBlock { Text = hint, FontSize = 11, Foreground = UiTheme.Br(UiTheme.ColFgMuted), TextTrimming = TextTrimming.CharacterEllipsis });
            row.Children.Add(sp);

            b.Child = row;
            return b;
        }

        private void PopulateUsbCombo(List<UsbDriveInfo> list)
        {
            _usbCombo.Items.Clear();
            foreach (UsbDriveInfo u in list)
                _usbCombo.Items.Add(u);
            _usbCombo.DisplayMemberPath = "DisplayText";
            if (_usbCombo.Items.Count > 0) _usbCombo.SelectedIndex = 0;
        }

        private void RefreshUsbList()
        {
            List<UsbDriveInfo> list = NativeWin32.EnumerateUsbDrives();
            PopulateUsbCombo(list);
            UpdateStep2Summary();
        }

        public void SelectMode(string mode)
        {
            _selectedMode = mode == "usb" ? "usb" : "nousb";
            bool noUsb = _selectedMode == "nousb";

            RefreshModeCardVisuals();

            bool showingUsb = !noUsb;
            bool wasVisible = _usbPickerPanel.Visibility == Visibility.Visible;
            _usbPickerPanel.Visibility = showingUsb ? Visibility.Visible : Visibility.Collapsed;
            if (showingUsb && !wasVisible && IsLoaded)
                UiAnim.FadeSlideIn(_usbPickerPanel, 0, -10, 200, 0);

            _chkFastBoot.Visibility = noUsb ? Visibility.Visible : Visibility.Collapsed;
            UiTheme.SetButtonContent(_btnStart, noUsb ? "Preparar instalación sin USB" : "Grabar USB ahora", noUsb ? UiTheme.IconBolt : UiTheme.IconUsb);
            UpdateStep2Summary();
        }

        private void AutoDetectIso()
        {
            if (!string.IsNullOrEmpty(_preIso) && File.Exists(_preIso))
            {
                SetIso(_preIso);
                return;
            }
            string[] dirs =
            {
                AppDomain.CurrentDomain.BaseDirectory,
                System.IO.Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "Downloads")
            };
            foreach (string dir in dirs)
            {
                try
                {
                    if (!Directory.Exists(dir)) continue;
                    string[] hits = Directory.GetFiles(dir, "ranitaxos-*.iso");
                    foreach (string h in hits)
                    {
                        if (h.IndexOf("-test-", StringComparison.OrdinalIgnoreCase) < 0)
                        {
                            SetIso(h);
                            return;
                        }
                    }
                    if (hits.Length > 0)
                    {
                        SetIso(hits[0]);
                        return;
                    }
                }
                catch { }
            }
        }

        private void PickIsoFile()
        {
            OpenFileDialog dlg = new OpenFileDialog
            {
                Title = "Elegir imagen ISO de RanitaxOS",
                Filter = "Imágenes ISO (*.iso)|*.iso|Todos los archivos (*.*)|*.*"
            };
            if (dlg.ShowDialog(this) == true)
                SetIso(dlg.FileName);
        }

        public void SetIso(string path)
        {
            _selectedIsoPath = path;
            FileInfo fi = new FileInfo(path);
            _isoPathTxt.Text = path;
            _isoPathTxt.Foreground = UiTheme.Br(UiTheme.ColFgStrong);
            _isoMetaTxt.Text = fi.Exists ? string.Format("Tamaño: {0:0.00} GiB ({1})", fi.Length / (1024.0 * 1024.0 * 1024.0), fi.Name) : "";
            _isoMetaTxt.Foreground = UiTheme.Br(UiTheme.ColPrimary);
            UpdateStep2Summary();
        }

        private void OnWindowDragOver(object sender, DragEventArgs e)
        {
            string iso = ExtractDroppedIsoPath(e.Data);
            if (!string.IsNullOrEmpty(iso) && !_busy)
            {
                e.Effects = DragDropEffects.Copy;
                e.Handled = true;
                if (_dropOverlay.Visibility != Visibility.Visible)
                {
                    _dropOverlay.Visibility = Visibility.Visible;
                    UiAnim.FadeSlideIn(_dropOverlay, 0, 0, 140, 0);
                }
            }
            else
            {
                e.Effects = DragDropEffects.None;
                e.Handled = true;
            }
        }

        private void OnWindowDragLeave(object sender, DragEventArgs e)
        {
            _dropOverlay.Visibility = Visibility.Collapsed;
        }

        private void OnWindowDrop(object sender, DragEventArgs e)
        {
            _dropOverlay.Visibility = Visibility.Collapsed;
            if (_busy) return;
            string iso = ExtractDroppedIsoPath(e.Data);
            if (!string.IsNullOrEmpty(iso))
            {
                SetIso(iso);
                if (_currentStep == 0)
                    SwitchStep(1);
                UiAnim.FrogHop(_logoBox);
            }
        }

        private static string ExtractDroppedIsoPath(IDataObject data)
        {
            if (data == null || !data.GetDataPresent(DataFormats.FileDrop)) return null;
            string[] files = data.GetData(DataFormats.FileDrop) as string[];
            if (files == null || files.Length == 0) return null;
            foreach (string f in files)
            {
                if (!string.IsNullOrEmpty(f) && f.EndsWith(".iso", StringComparison.OrdinalIgnoreCase) && File.Exists(f))
                    return f;
            }
            return null;
        }

        private async void VerifySelectedIsoShaAsync()
        {
            if (string.IsNullOrEmpty(_selectedIsoPath) || !File.Exists(_selectedIsoPath))
            {
                MessageBox.Show("Elige primero un archivo .iso.", "Verificar SHA-256", MessageBoxButton.OK, MessageBoxImage.Information);
                return;
            }
            _isoMetaTxt.Text = "Calculando SHA-256…";
            _isoMetaTxt.Foreground = UiTheme.Br(UiTheme.ColFgMuted);
            try
            {
                CancellationTokenSource cts = new CancellationTokenSource();
                string sha = await IsoOps.ComputeSha256Async(_selectedIsoPath, delegate(double pct)
                {
                    Dispatcher.BeginInvoke(new Action(delegate { _isoMetaTxt.Text = string.Format("Calculando SHA-256… {0:0} %", pct); }));
                }, cts.Token);

                string sidecar = _selectedIsoPath + ".sha256";
                if (File.Exists(sidecar))
                {
                    string expected = File.ReadAllText(sidecar).Split(new[] { ' ', '\t', '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries)[0].ToLowerInvariant();
                    bool match = string.Equals(sha, expected, StringComparison.OrdinalIgnoreCase);
                    _isoMetaTxt.Text = match ? "SHA-256 verificado (coincide con .sha256): " + sha.Substring(0, 16) + "…" : "¡ATENCIÓN! El SHA-256 NO coincide.";
                    _isoMetaTxt.Foreground = UiTheme.Br(match ? UiTheme.ColPrimary : UiTheme.ColErr);
                }
                else
                {
                    _isoMetaTxt.Text = "SHA-256: " + sha;
                    _isoMetaTxt.Foreground = UiTheme.Br(UiTheme.ColPrimary);
                }
            }
            catch (Exception ex)
            {
                _isoMetaTxt.Text = "Error calculando SHA-256: " + ex.Message;
                _isoMetaTxt.Foreground = UiTheme.Br(UiTheme.ColErr);
            }
        }

        private void UpdateStep2Summary()
        {
            List<string> notes = new List<string>();
            bool hardBlock = false;
            if (_diag != null)
            {
                if (_selectedMode == "nousb")
                {
                    if (_diag.FirmwareType != "UEFI")
                    {
                        notes.Add("• El modo sin USB requiere arranque UEFI (tu PC está en BIOS; usa Pendrive USB).");
                        hardBlock = true;
                    }
                    if (_diag.BitLockerState == "Activo")
                    {
                        notes.Add("• BitLocker está activo en C:. Suspéndelo antes de usar el modo sin USB.");
                        hardBlock = true;
                    }
                    if (_diag.SecureBootEnabled == true)
                    {
                        notes.Add("• Secure Boot está activo: el arranque único UEFI fallaría y volvería a Windows. Desactívalo en BIOS/UEFI (Configuración → Recuperación → Inicio avanzado → UEFI) y vuelve a analizar, o usa el modo Pendrive USB.");
                        hardBlock = true;
                    }
                    if (_diag.HasTempPartition)
                    {
                        notes.Add("• Ya existe la partición RANITAXBOOT (" + _diag.TempDriveLetter + ":). Reinicia para instalar, o vuelve al paso 1 y pulsa «Limpiar RANITAXBOOT» antes de prepararla de nuevo.");
                        hardBlock = true;
                    }
                    if (_diag.CDriveFreeGb < 12)
                    {
                        notes.Add("• Se requieren al menos 12 GB libres en C: para reducir ~5,5 GB de forma segura.");
                        hardBlock = true;
                    }
                }
                else
                {
                    if (_usbCombo.Items.Count == 0)
                        notes.Add("• No se detectó ningún pendrive USB. Conecta uno de 8 GB o más y pulsa «Actualizar».");
                    UsbDriveInfo selUsb = _usbCombo.SelectedItem as UsbDriveInfo;
                    if (selUsb != null && IsoOps.IsIsoOnUsb(_selectedIsoPath, selUsb))
                    {
                        notes.Add("• La ISO está guardada en el mismo pendrive que vas a borrar. Cópiala primero a tu PC (por ejemplo a Descargas).");
                        hardBlock = true;
                    }
                    if (_diag.SecureBootEnabled == true)
                        notes.Add("• Secure Boot está activo: podrás grabar el pendrive ahora, pero recuerda desactivarlo en BIOS/UEFI antes de arrancar desde el USB (luego puedes reactivarlo con sbctl).");
                }
            }
            if (string.IsNullOrEmpty(_selectedIsoPath) || !File.Exists(_selectedIsoPath))
                notes.Add("• Selecciona o arrastra la imagen oficial ranitaxos-*.iso.");

            if (notes.Count == 0)
            {
                _step2WarnBox.Visibility = Visibility.Collapsed;
                _step2WarnTxt.Text = "";
            }
            else
            {
                _step2WarnBox.Visibility = Visibility.Visible;
                Color accent = hardBlock ? UiTheme.ColErr : UiTheme.ColWarn;
                _step2WarnBox.Background = UiTheme.Br(hardBlock ? UiTheme.ColErrBg : UiTheme.ColWarnBg);
                _step2WarnBox.BorderBrush = UiTheme.Br(accent);
                _step2WarnTxt.Foreground = UiTheme.Br(accent);
                _step2WarnTxt.Text = string.Join("\n", notes.ToArray());
            }

            bool ready = !string.IsNullOrEmpty(_selectedIsoPath) && File.Exists(_selectedIsoPath);
            if (_diag != null && _selectedMode == "nousb")
                ready = ready && _diag.FirmwareType == "UEFI" && _diag.BitLockerState != "Activo" && _diag.SecureBootEnabled != true && _diag.CDriveFreeGb >= 12 && !_diag.HasTempPartition;
            else if (_selectedMode == "usb")
                ready = ready && _usbCombo.SelectedItem != null && !IsoOps.IsIsoOnUsb(_selectedIsoPath, _usbCombo.SelectedItem as UsbDriveInfo);

            _btnStart.IsEnabled = ready && !_busy;
        }

        public void SetProgressState(string title, string sub, double pct, bool active)
        {
            _progTitle.Text = title ?? "";
            _progSub.Text = sub ?? "";
            UpdateProgressBar(pct, active && IsLoaded);
            SetShimmerActive(active);
        }

        public void AppendLogLine(string line)
        {
            _logBox.AppendText(line + "\r\n");
            _logBox.ScrollToEnd();
        }

        private void UpdateProgressBar(double pct, bool animate)
        {
            if (pct < 0) pct = 0;
            if (pct > 100) pct = 100;
            _lastPct = pct;
            _progPctTxt.Text = string.Format("{0:0} %", pct);

            double trackW = _progTrack.ActualWidth > 4 ? (_progTrack.ActualWidth - 2) : 820;
            double targetW = Math.Round(trackW * pct / 100.0);
            if (animate)
            {
                UiAnim.AnimateWidth(_progFill, targetW, 240);
            }
            else
            {
                _progFill.BeginAnimation(FrameworkElement.WidthProperty, null);
                _progFill.Width = targetW;
            }
        }

        private void SetShimmerActive(bool active)
        {
            if (active)
            {
                _progDot.Fill = UiTheme.Br(UiTheme.ColPrimary);
                UiAnim.StartPulse(_progDot, 0.35, 1.0, 0.75);
                if (IsLoaded)
                {
                    _progShimmer.Visibility = Visibility.Visible;
                    TranslateTransform tt = _progShimmer.RenderTransform as TranslateTransform;
                    if (tt == null)
                    {
                        tt = new TranslateTransform(-120, 0);
                        _progShimmer.RenderTransform = tt;
                    }
                    double maxW = _progTrack.ActualWidth > 100 ? _progTrack.ActualWidth + 40 : 860;
                    DoubleAnimation sweep = new DoubleAnimation(-120, maxW, new Duration(TimeSpan.FromSeconds(1.5)))
                    {
                        RepeatBehavior = RepeatBehavior.Forever
                    };
                    tt.BeginAnimation(TranslateTransform.XProperty, sweep);
                }
            }
            else
            {
                UiAnim.StopPulse(_progDot, 1.0);
                _progShimmer.Visibility = Visibility.Collapsed;
                TranslateTransform tt = _progShimmer.RenderTransform as TranslateTransform;
                if (tt != null) tt.BeginAnimation(TranslateTransform.XProperty, null);
            }
        }

        private void CopyLogToClipboard()
        {
            try
            {
                Clipboard.SetText(_logBox.Text ?? "");
                UiTheme.SetButtonContent(_btnCopyLog, "Copiado", UiTheme.IconCheck);
                DispatcherTimer t = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(1600) };
                t.Tick += delegate
                {
                    t.Stop();
                    UiTheme.SetButtonContent(_btnCopyLog, "Copiar registro", UiTheme.IconCopy);
                };
                t.Start();
            }
            catch { }
        }

        private void AppendLog(string line)
        {
            Dispatcher.BeginInvoke(new Action(delegate
            {
                AppendLogLine(line);
            }));
        }

        private async void StartExecution()
        {
            if (_busy) return;
            if (!NativeWin32.IsAdministrator())
            {
                MessageBoxResult r = MessageBox.Show(
                    "Para modificar discos o escribir un USB se necesitan permisos de administrador de Windows.\n\n¿Reiniciar el asistente como administrador ahora?",
                    "Permisos de administrador",
                    MessageBoxButton.YesNo,
                    MessageBoxImage.Information);
                if (r == MessageBoxResult.Yes)
                {
                    string args = string.Format("--mode={0} --iso=\"{1}\"", _selectedMode, _selectedIsoPath);
                    if (NativeWin32.RelaunchAsAdmin(args))
                        Close();
                }
                return;
            }

            if (_selectedMode == "usb")
            {
                UsbDriveInfo targetUsb = _usbCombo.SelectedItem as UsbDriveInfo;
                if (targetUsb == null) return;
                MessageBoxResult warn = MessageBox.Show(
                    string.Format("Se borrarán TODOS los datos de:\n\n{0}\n\n¿Continuar?", targetUsb.DisplayText),
                    "Confirmar grabación en USB",
                    MessageBoxButton.YesNo,
                    MessageBoxImage.Warning);
                if (warn != MessageBoxResult.Yes) return;
            }
            else
            {
                // Tras el reinicio automático ya se confirmó antes: seguir sin volver a preguntar.
                bool resuming = ResumeAfterReboot && !_resumeConfirmUsed;
                _resumeConfirmUsed = true;
                if (!resuming)
                {
                    MessageBoxResult warn = MessageBox.Show(
                        "Se reservarán ~5,5 GB temporales desde C: en una partición FAT32 llamada RANITAXBOOT y se programará el próximo reinicio para entrar al instalador.\n\nWindows permanecerá intacto.\n¿Continuar?",
                        "Confirmar preparación sin USB",
                        MessageBoxButton.YesNo,
                        MessageBoxImage.Question);
                    if (warn != MessageBoxResult.Yes) return;
                }
            }

            _busy = true;
            _cts = new CancellationTokenSource();
            _logBox.Clear();
            _btnCancel.Visibility = Visibility.Visible;
            _btnCancel.IsEnabled = true;
            _btnDoneBack.Visibility = Visibility.Collapsed;
            _btnRebootNow.Visibility = Visibility.Collapsed;
            UiAnim.AnimateBorder(_progCard, UiTheme.ColBorder, 180);
            UiAnim.AnimateBackground(_progCard, UiTheme.ColSurface, 180);
            SetProgressState("Preparando…", "", 0, true);
            SwitchStep(2);

            try
            {
                if (_selectedMode == "nousb")
                {
                    bool disableFast = _chkFastBoot.IsChecked == true;
                    Func<System.Threading.Tasks.Task<string>> prepare = delegate
                    {
                        return IsoOps.PrepareNoUsbBootAsync(
                            _selectedIsoPath,
                            disableFast,
                            delegate(string stepTxt) { Dispatcher.BeginInvoke(new Action(delegate { _progTitle.Text = stepTxt; })); },
                            delegate(double pct) { Dispatcher.BeginInvoke(new Action(delegate { UpdateProgressBar(pct, true); })); },
                            AppendLog,
                            _cts.Token);
                    };

                    string guid = null;
                    bool waitingReboot = false;
                    Exception failure = null;
                    try
                    {
                        ShrinkSpaceException sx = null;
                        try { guid = await prepare(); }
                        catch (ShrinkSpaceException e1) { sx = e1; }

                        if (sx != null)
                        {
                            AppendLog(sx.Message);
                            // Si ya se liberó todo antes del reinicio, no hay nada más que probar.
                            if (sx.LacksFreeSpace || IsoOps.HasPendingFreeUp)
                                throw new InvalidOperationException(sx.LacksFreeSpace ? sx.Message : FinalShrinkError(sx.AvailableMb));
                            if (!AskAutoFreeUp(sx))
                                throw new InvalidOperationException(sx.Message + " Puedes volver a intentarlo y dejar que el asistente lo arregle, o usar el modo «Grabar en pendrive USB».");

                            SetProgressState("Liberando espacio en C:…", "Hibernación, puntos de restauración y memoria virtual.", _lastPct, true);
                            bool needReboot = await IsoOps.FreeUpShrinkSpaceAsync(AppendLog, _cts.Token);
                            if (needReboot)
                            {
                                if (!await IsoOps.ScheduleResumeAfterLogonAsync(_selectedIsoPath, AppendLog))
                                    throw new InvalidOperationException("No se pudo programar que el asistente se abra solo tras reiniciar.");
                                waitingReboot = true;
                                SetProgressState("Hace falta reiniciar", "Al volver a Windows el asistente se abrirá solo y seguirá donde quedó.", 100, false);
                                UiAnim.AnimateBorder(_progCard, UiTheme.ColWarn, 200);
                                AppendLog("Reinicio pendiente: el asistente continuará solo al iniciar sesión.");
                                MessageBoxResult rb = MessageBox.Show(
                                    "Para terminar de liberar espacio hay que reiniciar Windows.\n\nAl volver a iniciar sesión, el asistente se abrirá solo y seguirá con la preparación.\n\nGuarda tu trabajo. ¿Reiniciar ahora?",
                                    "Reiniciar para continuar",
                                    MessageBoxButton.YesNo,
                                    MessageBoxImage.Question);
                                if (rb == MessageBoxResult.Yes)
                                {
                                    Process.Start(new ProcessStartInfo { FileName = "shutdown.exe", Arguments = "/r /t 5", UseShellExecute = false, CreateNoWindow = true });
                                    Close();
                                }
                            }
                            else
                            {
                                ShrinkSpaceException sx2 = null;
                                try { guid = await prepare(); }
                                catch (ShrinkSpaceException e2) { sx2 = e2; }
                                if (sx2 != null)
                                    throw new InvalidOperationException(FinalShrinkError(sx2.AvailableMb));
                            }
                        }
                    }
                    catch (Exception ex)
                    {
                        failure = ex;
                    }

                    // Al terminar, fallar o cancelar, devolver hibernación y memoria virtual como estaban.
                    if (!waitingReboot)
                        await IsoOps.RestoreFreedUpSettingsAsync(AppendLog);
                    if (failure != null)
                        System.Runtime.ExceptionServices.ExceptionDispatchInfo.Capture(failure).Throw();
                    if (waitingReboot)
                        return;

                    SetProgressState("¡Instalador de RanitaxOS listo!", "Al reiniciar tu PC entrará directo al escritorio en vivo de RanitaxOS para instalar.", 100, false);
                    UiAnim.AnimateBorder(_progCard, UiTheme.ColPrimary, 240);
                    UiAnim.FrogHop(_logoBox);
                    AppendLog("Completado. GUID de arranque único: " + guid);
                    _btnRebootNow.Visibility = Visibility.Visible;
                }
                else
                {
                    UsbDriveInfo targetUsb = _usbCombo.SelectedItem as UsbDriveInfo;
                    SetProgressState("Validando imagen ISO…", "", 5, true);
                    string err = await IsoOps.ValidateIsoAsync(_selectedIsoPath, AppendLog, _cts.Token);
                    if (!string.IsNullOrEmpty(err)) throw new InvalidOperationException(err);

                    _progTitle.Text = "Escribiendo RanitaxOS en " + targetUsb.FriendlyName + "…";
                    await IsoOps.WriteIsoToUsbAsync(
                        _selectedIsoPath,
                        targetUsb,
                        delegate(double pct, string sub)
                        {
                            Dispatcher.BeginInvoke(new Action(delegate
                            {
                                UpdateProgressBar(pct, false);
                                _progSub.Text = sub;
                            }));
                        },
                        AppendLog,
                        _cts.Token);

                    SetProgressState("¡USB listo para arrancar!", "Reinicia tu PC, abre el menú de arranque (F8/F11/F12) y elige el pendrive USB.", 100, false);
                    UiAnim.AnimateBorder(_progCard, UiTheme.ColPrimary, 240);
                    UiAnim.FrogHop(_logoBox);
                }
            }
            catch (Exception ex)
            {
                // Cancelar a mitad de un diskpart hace que éste salga con código -1 y el llamador lanza
                // InvalidOperationException, no OperationCanceledException: el rollback ya corrió, así que
                // se rotula como cancelación (y no como error) cuando la cancelación fue real.
                bool cancelled = ex is OperationCanceledException || (_cts != null && _cts.IsCancellationRequested);
                if (cancelled)
                {
                    SetProgressState("Operación cancelada", "Se detuvo a pedido tuyo; se deshicieron los cambios.", _lastPct, false);
                    _progDot.Fill = UiTheme.Br(UiTheme.ColWarn);
                    UiAnim.AnimateBorder(_progCard, UiTheme.ColWarn, 200);
                    AppendLog("Cancelado por el usuario.");
                }
                else
                {
                    SetProgressState("No se pudo completar", ex.Message, _lastPct, false);
                    _progDot.Fill = UiTheme.Br(UiTheme.ColErr);
                    UiAnim.AnimateBorder(_progCard, UiTheme.ColErr, 200);
                    AppendLog("ERROR: " + ex.Message);
                }
            }
            finally
            {
                _busy = false;
                _btnCancel.Visibility = Visibility.Collapsed;
                _btnDoneBack.Visibility = Visibility.Visible;
                RunDiagnosticsAsync();
            }
        }

        private async void RunCleanup()
        {
            if (_busy || _diag == null || !_diag.HasTempPartition) return;
            if (!NativeWin32.IsAdministrator())
            {
                if (NativeWin32.RelaunchAsAdmin(""))
                    Close();
                return;
            }

            MessageBoxResult r = MessageBox.Show(
                string.Format("Se eliminará la partición temporal {0}: (RANITAXBOOT), su entrada UEFI, se devolverán los ~5,5 GB a C: y se restaurará Inicio rápido si fue desactivado.\n\n¿Continuar?", _diag.TempDriveLetter),
                "Limpiar partición temporal",
                MessageBoxButton.YesNo,
                MessageBoxImage.Warning);
            if (r != MessageBoxResult.Yes) return;

            _busy = true;
            _logBox.Clear();
            _btnCancel.Visibility = Visibility.Collapsed;
            _btnRebootNow.Visibility = Visibility.Collapsed;
            _btnDoneBack.Visibility = Visibility.Collapsed;
            SetProgressState("Limpiando partición temporal RANITAXBOOT…", "Devolviendo espacio a C:…", 50, true);
            SwitchStep(2);

            try
            {
                await IsoOps.CleanNoUsbBootAsync(_diag.TempDriveLetter, AppendLog, CancellationToken.None);
                IsoOps.RemoveResumeTask();
                await IsoOps.RestoreFreedUpSettingsAsync(AppendLog);
                SetProgressState("Limpieza completada", "La partición temporal fue eliminada y el espacio volvió a C:.", 100, false);
                UiAnim.AnimateBorder(_progCard, UiTheme.ColPrimary, 240);
                UiAnim.FrogHop(_logoBox);
                RunDiagnosticsAsync();
            }
            catch (Exception ex)
            {
                SetProgressState("Error durante la limpieza", ex.Message, _lastPct, false);
                _progDot.Fill = UiTheme.Br(UiTheme.ColErr);
                UiAnim.AnimateBorder(_progCard, UiTheme.ColErr, 200);
                AppendLog("ERROR: " + ex.Message);
            }
            finally
            {
                _busy = false;
                _btnDoneBack.Visibility = Visibility.Visible;
            }
        }
    }
}
