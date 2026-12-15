using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Runtime.InteropServices;
using System.Windows.Forms;

public static class DwmHelper
{
    [DllImport("dwmapi.dll")]
    static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);

    public static void ApplyRoundedCorners(IntPtr hwnd)
    {
        ApplyWindowFrame(hwnd, false);
    }

    public static void ApplyWindowFrame(IntPtr hwnd, bool dark)
    {
        try
        {
            int pref = 2;
            DwmSetWindowAttribute(hwnd, 33, ref pref, sizeof(int));
            int d = dark ? 1 : 0;
            DwmSetWindowAttribute(hwnd, 20, ref d, sizeof(int));
        }
        catch { }
    }
}

// 现代 Fluent Light UI 组件：圆角卡片 / 胶囊标签 / 扁平按钮
public class CardPanel : Panel
{
    public int Radius = 10;
    public Color BorderColor = Color.FromArgb(226, 232, 240);

    public CardPanel()
    {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint |
                 ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
        BackColor = Color.White;
    }

    public static GraphicsPath Round(Rectangle r, int radius)
    {
        int d = radius * 2;
        GraphicsPath p = new GraphicsPath();
        p.AddArc(r.X, r.Y, d, d, 180, 90);
        p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
        p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure();
        return p;
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
        Rectangle r = new Rectangle(0, 0, Width - 1, Height - 1);
        using (GraphicsPath path = Round(r, Radius))
        {
            using (SolidBrush b = new SolidBrush(BackColor)) e.Graphics.FillPath(b, path);
            using (Pen pen = new Pen(BorderColor)) e.Graphics.DrawPath(pen, path);
        }
    }
}

public class PillLabel : Control
{
    public Color FillColor = Color.FromArgb(238, 242, 255);
    public Color TextColor = Color.FromArgb(79, 70, 229);
    public int Radius = 13;

    public PillLabel()
    {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint |
                 ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw |
                 ControlStyles.SupportsTransparentBackColor, true);
        BackColor = Color.Transparent;
        ForeColor = Color.FromArgb(79, 70, 229);
        Font = new Font("Microsoft YaHei UI", 8.5F, FontStyle.Bold);
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
        Rectangle r = new Rectangle(0, 0, Width - 1, Height - 1);
        using (GraphicsPath path = CardPanel.Round(r, Math.Min(Radius, Height / 2)))
        {
            using (SolidBrush b = new SolidBrush(FillColor)) e.Graphics.FillPath(b, path);
        }
        TextRenderer.DrawText(e.Graphics, Text, Font, ClientRectangle, TextColor,
            TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter |
            TextFormatFlags.NoPadding | TextFormatFlags.EndEllipsis);
    }
}

public class FlatButton : Button
{
    public bool Primary;
    public Image Glyph;
    public Color Accent = Color.FromArgb(79, 70, 229);
    public Color AccentDark = Color.FromArgb(67, 56, 202);
    public Color AccentSoft = Color.FromArgb(238, 242, 255);
    public Color Line = Color.FromArgb(203, 213, 225);
    public Color Ink = Color.FromArgb(15, 23, 42);
    public Color NormalFill = Color.White;
    public Color HoverFill = Color.FromArgb(241, 245, 249);
    public int Radius = 8;
    public int GlyphSize = 18;
    bool hover, down;

    public FlatButton()
    {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint |
                 ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
        FlatStyle = FlatStyle.Flat;
        FlatAppearance.BorderSize = 0;
        BackColor = Color.White;
        ForeColor = Ink;
        Font = new Font("Microsoft YaHei UI", 9F);
        Cursor = Cursors.Hand;
        TextAlign = ContentAlignment.MiddleCenter;
    }

    protected override void OnMouseEnter(EventArgs e) { hover = true; Invalidate(); base.OnMouseEnter(e); }
    protected override void OnMouseLeave(EventArgs e) { hover = false; down = false; Invalidate(); base.OnMouseLeave(e); }
    protected override void OnMouseDown(MouseEventArgs e) { down = true; Invalidate(); base.OnMouseDown(e); }
    protected override void OnMouseUp(MouseEventArgs e) { down = false; Invalidate(); base.OnMouseUp(e); }

    protected override void OnPaint(PaintEventArgs e)
    {
        e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
        Color fill, txt;
        if (Primary) { fill = down ? Color.FromArgb(55, 48, 163) : (hover ? AccentDark : Accent); txt = Color.White; }
        else if (down) { fill = AccentSoft; txt = Ink; }
        else if (hover) { fill = HoverFill; txt = Ink; }
        else { fill = NormalFill; txt = Ink; }

        Rectangle r = new Rectangle(0, 0, Width - 1, Height - 1);
        using (GraphicsPath path = CardPanel.Round(r, Radius))
        {
            using (SolidBrush b = new SolidBrush(fill)) e.Graphics.FillPath(b, path);
            if (!Primary)
                using (Pen pen = new Pen(Line)) e.Graphics.DrawPath(pen, path);
        }

        int gsize = Math.Min(26, Math.Max(16, Height * 17 / 50));
        int textLeft = 0, textWidth = Width;
        if (Glyph != null && Text.Length > 0)
        {
            int gx = (int)(Height * 0.26);
            e.Graphics.DrawImage(Glyph, new Rectangle(gx, (Height - gsize) / 2, gsize, gsize));
            textLeft = gx + gsize + (int)(Height * 0.13);
            textWidth = Width - textLeft - 8;
        }
        else if (Glyph != null)
        {
            e.Graphics.DrawImage(Glyph, new Rectangle((Width - gsize) / 2, (Height - gsize) / 2, gsize, gsize));
        }

        if (Text.Length > 0)
            TextRenderer.DrawText(e.Graphics, Text, Font,
                new Rectangle(textLeft, 0, textWidth, Height), txt,
                (Glyph != null ? TextFormatFlags.Left : TextFormatFlags.HorizontalCenter) |
                TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding |
                TextFormatFlags.EndEllipsis);
    }
}
