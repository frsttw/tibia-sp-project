using System;
using System.Drawing;
using System.Linq;
using System.Reflection;
using System.Threading.Tasks;
using System.Windows.Forms;

[assembly: AssemblyTitle("Tibia SP Project - FRSTT Edition")]
[assembly: AssemblyProduct("Tibia SP Project - FRSTT Edition")]
[assembly: AssemblyCompany("frsttw")]
[assembly: AssemblyVersion("0.1.0.0")]

internal sealed class Setup : Form
{
    private static readonly Color Ink = Color.FromArgb(15, 13, 16);
    private static readonly Color Panel = Color.FromArgb(29, 23, 27);
    private static readonly Color Accent = Color.FromArgb(138, 34, 54);
    private static readonly Color TextColor = Color.FromArgb(245, 239, 231);
    private const string Product = "Tibia SP Project — FRSTT Edition";
    private readonly TextBox client = new TextBox();
    private readonly TextBox server = new TextBox();
    private readonly Button language = new Button();
    private readonly Label intro = new Label();
    private readonly Label status = new Label();
    private readonly Label clientName = new Label();
    private readonly Label serverName = new Label();
    private readonly Button chooseClient = new Button();
    private readonly Button chooseServer = new Button();
    private readonly Button check = new Button();
    private readonly Button install = new Button();
    private readonly Button remove = new Button();
    private bool working;
    private bool portuguese = System.Globalization.CultureInfo.CurrentUICulture.TwoLetterISOLanguageName == "pt";
    private string T(string pt, string en) { return portuguese ? pt : en; }

    [STAThread]
    private static int Main(string[] args)
    {
        if (args.Length != 0)
        {
            if (args.Length != 3 || !new[] { "check", "install", "remove" }.Contains(args[0])) return 2;
            try
            {
                using (var package = new Package(args[1], args[2])) package.Run(args[0]);
                return 0;
            }
            catch (Exception error)
            {
                Console.Error.WriteLine(error.Message);
                return 1;
            }
        }
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        Application.Run(new Setup());
        return 0;
    }

    public Setup()
    {
        Text = Product;
        ForeColor = TextColor;
        BackColor = Ink;
        Font = new Font("Segoe UI", 10);
        ClientSize = new Size(726, 544);
        StartPosition = FormStartPosition.CenterScreen;
        AutoScaleMode = AutoScaleMode.Dpi;
        MaximizeBox = false;
        FormBorderStyle = FormBorderStyle.FixedDialog;

        var header = new PictureBox { Bounds = new Rectangle(0, 0, 726, 242), SizeMode = PictureBoxSizeMode.Zoom };
        using (var stream = Assembly.GetExecutingAssembly().GetManifestResourceStream("Cover"))
        using (var image = Image.FromStream(stream)) header.Image = new Bitmap(image);
        header.Disposed += (sender, args) => header.Image.Dispose();
        Controls.Add(header);

        Place(intro, 24, 253, 492, 55);
        Place(language, 536, 254, 166, 28);
        language.Click += (sender, args) =>
        {
            portuguese = !portuguese;
            Translate();
        };

        AddFolder(clientName, client, chooseClient, 314);
        AddFolder(serverName, server, chooseServer, 379);
        Place(status, 24, 441, 678, 35);
        status.AccessibleName = "Status";
        status.ForeColor = Color.FromArgb(231, 179, 184);

        Place(check, 24, 484, 150, 34);
        Place(remove, 187, 484, 150, 34);
        Place(install, 550, 484, 152, 34);
        install.BackColor = Accent;
        AcceptButton = check;
        check.Click += async (sender, args) => await Apply("check");
        install.Click += async (sender, args) => await Apply("install");
        remove.Click += async (sender, args) => await Apply("remove");

        Translate();
        FormClosing += (sender, args) => { args.Cancel = working; };
    }

    private void Place(Control control, int x, int y, int width, int height)
    {
        control.SetBounds(x, y, width, height);
        control.ForeColor = TextColor;
        if (!(control is Label)) control.BackColor = Panel;
        var button = control as Button;
        if (button != null)
        {
            button.FlatStyle = FlatStyle.Flat;
            button.FlatAppearance.BorderColor = Color.FromArgb(91, 52, 67);
        }
        Controls.Add(control);
    }

    private void AddFolder(Label label, TextBox field, Button button, int y)
    {
        Place(label, 24, y, 540, 22);
        Place(field, 24, y + 25, 542, 30);
        Place(button, 580, y + 22, 122, 31);
        button.Click += (sender, args) =>
        {
            using (var picker = new FolderBrowserDialog { ShowNewFolderButton = false,
                Description = label.Text, SelectedPath = field.Text })
                if (picker.ShowDialog(this) == DialogResult.OK) field.Text = picker.SelectedPath;
        };
    }

    private void Translate()
    {
        language.Text = T("English", "Português (Brasil)");
        language.AccessibleName = T("Mudar para inglês", "Switch to Brazilian Portuguese");
        intro.Text = T("Adicione os recursos da FRSTT Edition ao seu mundo local. Feche o jogo e o servidor antes de instalar.",
                       "Add FRSTT Edition features to your local world. Close the game and server before installing.");
        clientName.Text = T("Pasta do cliente OTClient 4.2", "OTClient 4.2 folder");
        serverName.Text = T("Pasta do servidor Canary 3.6.1", "Canary 3.6.1 server folder");
        client.AccessibleName = clientName.Text;
        server.AccessibleName = serverName.Text;
        chooseClient.Text = chooseServer.Text = T("Procurar…", "Browse…");
        check.Text = T("Verificar pastas", "Check folders");
        install.Text = T("Instalar edição", "Install edition");
        remove.Text = T("Remover edição", "Remove edition");
        status.Text = T("Escolha as duas pastas do seu mundo local.", "Choose both folders for your local world.");
    }

    private async Task Apply(string action)
    {
        string clientFolder = client.Text.Trim();
        string serverFolder = server.Text.Trim();
        working = true;
        foreach (Control control in Controls) if (control.TabStop) control.Enabled = false;
        status.Text = T("Aguarde…", "Please wait…");
        try
        {
            await Task.Run(() =>
            {
                using (var package = new Package(clientFolder, serverFolder)) package.Run(action);
            });
            if (action == "install")
                status.Text = T("Edição instalada. Abra seu mundo local normalmente.", "Edition installed. Open your local world as usual.");
            else if (action == "remove")
                status.Text = T("Edição removida. Os arquivos originais foram restaurados.", "Edition removed. The original files were restored.");
            else status.Text = T("As pastas são compatíveis com o instalador.", "Both folders are compatible with this installer.");
        }
        catch (Exception error)
        {
            status.Text = T("Confira os detalhes e tente novamente.", "Check the details and try again.");
            MessageBox.Show(this, error.Message, Product, MessageBoxButtons.OK, MessageBoxIcon.Warning);
        }
        finally
        {
            working = false;
            foreach (Control control in Controls) if (control.TabStop) control.Enabled = true;
        }
    }
}
