classdef DuctRoughnessApp < matlab.apps.AppBase
% =========================================================================
% Pancreatic Duct  |  Surface Roughness Analyser  v8  (light mode)
% Tampere University  —  Hafizur Rahman Chowdhury
% Supervisor: Aino Reunamo
%
% HOW TO RUN:
%   >> DuctRoughnessApp
%
% ROI:  Press "Select ROI" → a window opens with a side panel offering
%       3 selection techniques:
%         ▭  Rectangle      — click+drag one corner to the opposite corner
%         ⬠  Free Polygon   — click any number of points, then Finish Shape
%         ◯  Circle / Brush — click centre, drag outward to set radius
%       Pick whichever suits the region of interest, draw it directly on
%       the rotatable 3D surface, then press Analyse ROI. Works at any
%       rotation angle and on any surface (top/bottom/side).
%
% REQUIRES: Image Processing Toolbox
% =========================================================================

    properties (Access = public)
        UIFigure        matlab.ui.Figure
        LblFile         matlab.ui.control.Label
        BtnAdd          matlab.ui.control.Button
        BtnRun          matlab.ui.control.Button
        BtnROI          matlab.ui.control.Button
        BtnSaveCSV      matlab.ui.control.Button
        TxtLog          matlab.ui.control.TextArea
        SpinSeg         matlab.ui.control.Spinner
        SpinSmooth      matlab.ui.control.Spinner
        EdiVox          matlab.ui.control.EditField
        DropCmap        matlab.ui.control.DropDown
        EdiOut          matlab.ui.control.EditField
        Cards           cell          % 14 value labels
        TabGroup        matlab.ui.container.TabGroup
        Ax3D            matlab.ui.control.UIAxes
        AxHeat          matlab.ui.control.UIAxes
        AxStat          matlab.ui.control.UIAxes
        AxProf          matlab.ui.control.UIAxes
        AxH1            matlab.ui.control.UIAxes
        AxH2            matlab.ui.control.UIAxes
        AxH3            matlab.ui.control.UIAxes
        FilePath        char
        Mesh            struct
        Stats           struct
    end

    % ======================================================================
    methods (Access = private)

    % ── UI construction ────────────────────────────────────────────────────
    function build(app)
        SC = get(0,'ScreenSize');
        W = 1280; H = 820;
        app.UIFigure = uifigure( ...
            'Name','Roughness Analysis', ...
            'Position',[round((SC(3)-W)/2) round((SC(4)-H)/2) W H], ...
            'Color',[1.00 1.00 1.00]);

        % colours
        BG = [1.00 1.00 1.00];
        PN = [0.95 0.95 0.96];
        P2 = [0.90 0.91 0.93];
        AC = [0.28 0.55 0.88];
        GN = [0.14 0.68 0.48];
        TX = [0.12 0.12 0.14];
        SB = [0.38 0.40 0.44];
        BT = [0.85 0.86 0.88];
        F  = 'Arial';
        LH = H - 72;

        % title bar
        uilabel(app.UIFigure,'Text','Roughness Analysis', ...
            'Position',[10 H-44 400 32],'FontName',F,'FontSize',16, ...
            'FontWeight','bold','FontColor',TX,'BackgroundColor',BG);

        % ── LEFT PANEL  x=8 w=236 ─────────────────────────────────────────
        % Built BOTTOM-UP so nothing overflows or overlaps.
        % Fixed absolute y coords; log at bottom, cards above, buttons above that.
        LP = 236;
        lp = uipanel(app.UIFigure,'Position',[8 8 LP LH], ...
            'BackgroundColor',PN,'BorderType','none');
        PW = LP-16;   % usable inner width

        % ── LOG  y=4..82 ─────────────────────────────────────────────────
        logH = 80;
        lop = uipanel(lp,'Position',[0 4 LP logH], ...
            'BackgroundColor',PN,'BorderType','none');
        uibutton(lop,'push','Text','Clear', ...
            'Position',[LP-52 logH-20 46 16], ...
            'BackgroundColor',BT,'FontColor',TX,'FontName',F,'FontSize',7, ...
            'ButtonPushedFcn',@(~,~)set(app.TxtLog,'Value',{''}));
        app.TxtLog = uitextarea(lop, ...
            'Value',{'Ready. Add file, press Run.'}, ...
            'Position',[4 4 LP-8 logH-26], ...
            'BackgroundColor',P2,'FontColor',[0.05 0.45 0.15], ...
            'FontName','Courier New','FontSize',8,'Editable',false);

        % ── RESULT CARDS  y=88..340  (7 rows x 2 cols = 14 cards) ────────
        uilabel(lp,'Text','RESULTS', ...
            'Position',[8 342 PW 16], ...
            'FontName',F,'FontSize',9,'FontWeight','bold', ...
            'FontColor',AC,'BackgroundColor',PN);

        mnames = {'Ra (um)','Rq (um)','Rmax (um)','Rt (um)', ...
                  'Rsk','Rku','SV mm-1','R index', ...
                  'Area mm2','Vol mm3','Asm mm2', ...
                  'Voxels','Rp (um)','Rv (um)'};
        CH=26; GAP=2; PAD=6; MID=4;
        CW = floor((LP - 2*PAD - MID) / 2);
        LW = floor(CW * 0.53);
        VW = CW - LW;
        app.Cards = cell(1,14);
        for k = 1:14
            ck = mod(k-1,2);
            rk = floor((k-1)/2);
            cx = PAD + ck*(CW+MID);
            cy = 88 + rk*(CH+GAP);
            uipanel(lp,'Position',[cx cy CW CH], ...
                'BackgroundColor',P2,'BorderType','none');
            uilabel(lp,'Text',mnames{k}, ...
                'Position',[cx+3 cy+1 LW-3 CH-2], ...
                'FontName',F,'FontSize',7,'FontColor',SB, ...
                'BackgroundColor',P2,'HorizontalAlignment','left', ...
                'VerticalAlignment','center','WordWrap','off');
            app.Cards{k} = uilabel(lp,'Text','--', ...
                'Position',[cx+LW cy+1 VW CH-2], ...
                'FontName',F,'FontSize',9,'FontWeight','bold', ...
                'FontColor',AC,'BackgroundColor',P2, ...
                'HorizontalAlignment','right','VerticalAlignment','center', ...
                'WordWrap','off');
        end

        % ── SETTINGS  y=370..570 ─────────────────────────────────────────
        % Each row: 12px label + 22px control + 6px gap = 40px
        uilabel(lp,'Text','SETTINGS', ...
            'Position',[8 572 PW 16], ...
            'FontName',F,'FontSize',9,'FontWeight','bold', ...
            'FontColor',SB,'BackgroundColor',PN);

        % Segment label
        uilabel(lp,'Text','Segment label', ...
            'Position',[8 556 PW 13],'FontName',F,'FontSize',7, ...
            'FontColor',SB,'BackgroundColor',PN);
        app.SpinSeg = uispinner(lp,'Value',1,'Limits',[1 20],'Step',1, ...
            'Position',[8 532 PW 22], ...
            'BackgroundColor',P2,'FontColor',TX,'FontName',F);

        % Voxel size
        uilabel(lp,'Text','Voxel size mm (fallback)', ...
            'Position',[8 518 PW 13],'FontName',F,'FontSize',7, ...
            'FontColor',SB,'BackgroundColor',PN);
        app.EdiVox = uieditfield(lp,'text','Value','0.018', ...
            'Position',[8 494 PW 22], ...
            'BackgroundColor',P2,'FontColor',TX,'FontName',F);

        % Smoothing
        uilabel(lp,'Text','Smoothing iterations', ...
            'Position',[8 480 PW 13],'FontName',F,'FontSize',7, ...
            'FontColor',SB,'BackgroundColor',PN);
        app.SpinSmooth = uispinner(lp,'Value',8,'Limits',[1 30],'Step',1, ...
            'Position',[8 456 PW 22], ...
            'BackgroundColor',P2,'FontColor',TX,'FontName',F);

        % Colormap
        uilabel(lp,'Text','Heatmap colour', ...
            'Position',[8 442 PW 13],'FontName',F,'FontSize',7, ...
            'FontColor',SB,'BackgroundColor',PN);
        app.DropCmap = uidropdown(lp, ...
            'Items',{'jet','turbo','parula','hot','cool'},'Value','jet', ...
            'Position',[8 418 PW 22], ...
            'BackgroundColor',P2,'FontColor',TX,'FontName',F);

        % Output folder
        uilabel(lp,'Text','Output folder', ...
            'Position',[8 404 PW 13],'FontName',F,'FontSize',7, ...
            'FontColor',SB,'BackgroundColor',PN);
        app.EdiOut = uieditfield(lp,'text', ...
            'Value',fullfile(pwd,'CRS_Results'), ...
            'Position',[8 380 PW-32 22], ...
            'BackgroundColor',P2,'FontColor',TX,'FontName',F);
        uibutton(lp,'push','Text','...', ...
            'Position',[PW-20 380 30 22], ...
            'BackgroundColor',BT,'FontColor',TX,'FontName',F,'FontSize',9, ...
            'ButtonPushedFcn',@(~,~)app.cbOutDir());

        % ── ACTIONS  y=600..LH ───────────────────────────────────────────
        uilabel(lp,'Text','ANALYSE', ...
            'Position',[8 LH-24 PW 16], ...
            'FontName',F,'FontSize',9,'FontWeight','bold', ...
            'FontColor',GN,'BackgroundColor',PN);

        app.LblFile = uilabel(lp,'Text','No file loaded', ...
            'Position',[8 LH-46 PW 18], ...
            'FontName',F,'FontSize',8,'FontColor',SB, ...
            'BackgroundColor',P2,'HorizontalAlignment','center');

        app.BtnAdd = uibutton(lp,'push','Text','+ Add .seg.nrrd File', ...
            'Position',[8 LH-76 PW 26], ...
            'BackgroundColor',AC,'FontColor',[1 1 1], ...
            'FontName',F,'FontWeight','bold','FontSize',10, ...
            'ButtonPushedFcn',@(~,~)app.cbAdd());

        app.BtnRun = uibutton(lp,'push','Text','▶  Run Full Analysis', ...
            'Position',[8 LH-110 PW 30], ...
            'BackgroundColor',GN,'FontColor',[1 1 1], ...
            'FontName',F,'FontWeight','bold','FontSize',11, ...
            'ButtonPushedFcn',@(~,~)app.cbRun());

        app.BtnROI = uibutton(lp,'push','Text','◈  Select ROI  (4 points)', ...
            'Position',[8 LH-144 PW 28], ...
            'BackgroundColor',BT,'FontColor',TX, ...
            'FontName',F,'FontSize',10, ...
            'ButtonPushedFcn',@(~,~)app.cbROI());

        app.BtnSaveCSV = uibutton(lp,'push','Text','Save CSV', ...
            'Position',[8 LH-174 PW 26], ...
            'BackgroundColor',AC,'FontColor',[1 1 1], ...
            'FontName',F,'FontWeight','bold','FontSize',9, ...
            'ButtonPushedFcn',@(~,~)app.cbCSV());

        % ── RIGHT: plot tabs ───────────────────────────────────────────────
        RX = 252; RW = W - RX - 8;
        app.TabGroup = uitabgroup(app.UIFigure, ...
            'Position',[RX 8 RW LH]);
        TBG = P2;
        AH  = LH - 36;

        function ax = mkax(tab,bg,xc,yc,zc)
            ax = uiaxes(tab,'Position',[4 4 RW-14 AH], ...
                'Color',bg,'XColor',xc,'YColor',yc,'ZColor',zc,'GridColor',xc);
        end

        t1 = uitab(app.TabGroup,'Title','3D Model',   'BackgroundColor',TBG);
        t2 = uitab(app.TabGroup,'Title','3D Heatmap', 'BackgroundColor',TBG);
        t3 = uitab(app.TabGroup,'Title','Statistics', 'BackgroundColor',TBG);
        t4 = uitab(app.TabGroup,'Title','Profile',    'BackgroundColor',TBG);
        t5 = uitab(app.TabGroup,'Title','Heightmaps', 'BackgroundColor',TBG);

        app.Ax3D  = mkax(t1,P2,SB,SB,SB);
        app.AxHeat= mkax(t2,P2,SB,SB,SB);
        app.AxStat= mkax(t3,P2,SB,SB,SB);
        app.AxProf= mkax(t4,P2,SB,SB,SB);

        HW = floor((RW-22)/3);
        app.AxH1 = uiaxes(t5,'Position',[4       4 HW AH],'Color',P2,'XColor',SB,'YColor',SB);
        app.AxH2 = uiaxes(t5,'Position',[HW+10   4 HW AH],'Color',P2,'XColor',SB,'YColor',SB);
        app.AxH3 = uiaxes(t5,'Position',[2*HW+16 4 HW AH],'Color',P2,'XColor',SB,'YColor',SB);

        for ax = {app.Ax3D,app.AxHeat,app.AxStat,app.AxProf, ...
                  app.AxH1,app.AxH2,app.AxH3}
            title(ax{1},'Run analysis to populate', ...
                'Color',SB,'FontName',F,'FontSize',9);
        end
    end % build

    % ======================================================================
    %  CALLBACKS
    % ======================================================================
    function cbAdd(app)
        [fn,fp] = uigetfile( ...
            {'*.nrrd;*.seg.nrrd','NRRD files';'*.*','All'}, ...
            'Select .seg.nrrd file');
        if isequal(fn,0); return; end
        app.FilePath = fullfile(fp,fn);
        nm = fn;
        if numel(nm) > 36; nm = ['...' nm(end-33:end)]; end
        app.LblFile.Text = nm;
        app.lg(sprintf('File: %s',fn));
    end

    function cbOutDir(app)
        d = uigetdir(app.EdiOut.Value,'Output folder');
        if ~isequal(d,0); app.EdiOut.Value = d; end
    end

    function cbRun(app)
        if isempty(app.FilePath)
            uialert(app.UIFigure,'Add a .seg.nrrd file first.','No File');
            return;
        end
        app.lg(sprintf('Analysing: %s',app.LblFile.Text));
        try
            mesh  = app.runAnalysis(app.FilePath);
            app.Mesh = mesh;
            stats = app.calcMetrics(mesh, true(size(mesh.V,1),1));
            app.Stats = stats;
            app.fillCards(stats);
            app.drawNorm(mesh);
            app.drawHeat(mesh,stats,[]);
            app.drawStat(stats);
            app.drawProf(mesh,stats);
            app.drawHM(mesh);
            app.lg('Done.');
        catch ME
            app.lg(sprintf('ERROR: %s',ME.message));
            uialert(app.UIFigure,ME.message,'Error');
        end
    end

    % ── ROI: click 4 points, select by camera-space polygon ─────────────────
    % Everything is in camera-relative 2D space (right, up).
    % Clicks are recorded via get(ax,'CurrentPoint') near-plane, then
    % projected to camera space. All mesh vertices are projected the same way.
    % inpolygon in that shared 2D space gives exact on-screen selection.
    % ── ROI: PAINT directly on the visible surface, with an Eraser ─────────
    % This uses MATLAB's own patch-picking mechanism (ButtonDownFcn on the
    % surface patch returns the exact 3D point and face you clicked, via
    % event.IntersectionPoint) instead of any custom screen-projection
    % maths. This is the same mechanism MATLAB's own Data Tips use, and
    % it is exact: it always picks the actual visible front-facing
    % triangle under the cursor, with proper depth testing handled
    % internally by the graphics engine — never anything on the far/
    % hidden side of the duct.
    %
    % Workflow:
    %   ● Paint  — click/drag across the surface; every face you pass
    %              over (within a small picking radius) is added to the
    %              selection. This literally paints onto the skin.
    %   ✂ Eraser — same picking, but removes faces from the selection
    %              instead of adding them.
    %   Adjustable brush size lets you paint/erase a wider area per pass.
    function cbROI(app)
        if ~isfield(app.Mesh,'V') || isempty(fieldnames(app.Mesh))
            uialert(app.UIFigure,'Run full analysis first.','No Mesh');
            return;
        end
        m = app.Mesh;
        nv = size(m.V,1);
        nf = size(m.F,1);

        FW = 1180; FH = 800;
        rfig = uifigure('Name','ROI Selection — Surface Tools', ...
            'Color',[1.00 1.00 1.00],'Position',[80 50 FW FH]);

        SPW = 220;   % side panel width
        BH  = 48;    % top status bar height
        AW  = FW - SPW - 12;
        AH  = FH - BH - 12;

        % ── TOP STATUS BAR ───────────────────────────────────────────────
        lblStatus = uilabel(rfig, ...
            'Text','Choose a tool from the panel on the right.', ...
            'Position',[8 FH-BH+8 FW-330 32], ...
            'FontName','Arial','FontSize',12,'FontWeight','bold', ...
            'FontColor',[0.70 0.55 0.05],'BackgroundColor',[1.00 1.00 1.00]);

        btnAnalyse = uibutton(rfig,'push','Text','✔  Analyse ROI', ...
            'Position',[FW-318 FH-BH+8 100 32], ...
            'BackgroundColor',[0.28 0.55 0.88],'FontColor',[1 1 1], ...
            'FontName','Arial','FontWeight','bold','FontSize',10,'Enable','off', ...
            'ButtonPushedFcn',@(~,~)doAnalyse());
        btnClear = uibutton(rfig,'push','Text','Clear All', ...
            'Position',[FW-210 FH-BH+8 100 32], ...
            'BackgroundColor',[0.85 0.86 0.88],'FontColor',[0.12 0.12 0.14], ...
            'FontName','Arial','FontSize',10, ...
            'ButtonPushedFcn',@(~,~)clearAll());
        btnCancel = uibutton(rfig,'push','Text','✕','Position',[FW-100 FH-BH+8 92 32], ...
            'BackgroundColor',[0.50 0.14 0.14],'FontColor',[1 1 1], ...
            'FontName','Arial','FontSize',10, ...
            'ButtonPushedFcn',@(~,~)doCancel());

        % ── 3D AXES (left, main area) ────────────────────────────────────
        ax = uiaxes(rfig,'Position',[8 8 AW AH], ...
            'Color',[1.00 1.00 1.00],'XColor',[0.35 0.35 0.35], ...
            'YColor',[0.35 0.35 0.35],'ZColor',[0.35 0.35 0.35],'GridColor',[0.35 0.35 0.35]);

        % Base surface patch — coloured by roughness, as before.
        hSurf = patch(ax,'Faces',m.F,'Vertices',m.V,'FaceVertexCData',m.r_um, ...
            'FaceColor','interp','EdgeColor','none','PickableParts','visible');
        colormap(ax,app.DropCmap.Value);
        clim(ax,[0 prctile(m.r_um,98)]);
        cb = colorbar(ax); cb.Color=[0.35 0.35 0.35];
        cb.Label.String='Roughness (um)'; cb.Label.Color=[0.35 0.35 0.35];
        axis(ax,'equal','tight'); view(ax,45,30);
        lighting(ax,'gouraud'); camlight(ax,'headlight');
        xlabel(ax,'X (mm)','Color',[0.35 0.35 0.35]);
        ylabel(ax,'Y (mm)','Color',[0.35 0.35 0.35]);
        zlabel(ax,'Z (mm)','Color',[0.35 0.35 0.35]);

        % Overlay patch for the current selection — drawn on top in a
        % bright highlight colour, so the selection is unambiguous at a
        % glance while the underlying roughness colour stays visible
        % elsewhere on the surface.
        selFaceMask = false(nf,1);   % which FACES are currently selected
        hSel = patch(ax,'Faces',m.F(selFaceMask,:),'Vertices',m.V, ...
            'FaceColor',[1.00 0.55 0.10],'EdgeColor','none', ...
            'FaceAlpha',0.75,'PickableParts','none');

        % Live preview line for Rectangle/Polygon/Circle — drawn with real
        % 3D points captured via surface picking (event.IntersectionPoint),
        % so the outline always sits exactly on the visible skin, never
        % floating in front of or behind it.
        hold(ax,'on');
        hShapeLine = plot3(ax, NaN, NaN, NaN, '-', ...
            'Color',[1 0.9 0],'LineWidth',2.2);
        hMarkers = gobjects(0);
        hold(ax,'off');

        % ── SIDE PANEL (right) ────────────────────────────────────────────
        SX = FW - SPW;
        sp = uipanel(rfig,'Position',[SX 8 SPW AH], ...
            'BackgroundColor',[0.95 0.95 0.96],'BorderType','none');

        uilabel(sp,'Text','TOOL','Position',[10 AH-24 SPW-20 18], ...
            'FontName','Arial','FontSize',10,'FontWeight','bold', ...
            'FontColor',[0.45 0.62 0.88],'BackgroundColor',[0.95 0.95 0.96]);

        % -- 5 tool toggle buttons, single column --
        btnH = 30; btnGap = 6;
        yBtnTop = AH - 50;
        toolDefs = {
            'paint', '●  Paint',          [0.20 0.75 0.45];
            'erase', '✂  Eraser',         [0.80 0.30 0.30];
            'rect',  '▭  Rectangle',      [0.28 0.55 0.88];
            'poly',  '⬠  Polygon',        [0.65 0.45 0.85];
            'circ',  '◯  Circle',         [0.85 0.60 0.20];
        };

        toolBtns = struct();
        for ti = 1:5
            ykey  = toolDefs{ti,1};
            ylab  = toolDefs{ti,2};
            ycol  = toolDefs{ti,3};
            ypos  = yBtnTop - (ti-1)*(btnH+btnGap);
            b = uibutton(sp,'state','Text',ylab,'Value', ti==1, ...
                'Position',[8 ypos SPW-16 btnH], ...
                'BackgroundColor', ternary(ti==1, ycol, [0.85 0.86 0.88]), ...
                'FontColor',[1 1 1],'FontName','Arial','FontWeight','bold','FontSize',11, ...
                'ValueChangedFcn',@(~,~)setTool(ykey));
            toolBtns.(ykey) = b;
            toolColors.(ykey) = ycol;
        end

        % -- Description box (updates per tool) --
        yDesc = yBtnTop - 5*(btnH+btnGap) - 8 - 70;
        pnlDesc = uipanel(sp,'Position',[8 yDesc SPW-16 70], ...
            'BackgroundColor',[0.90 0.91 0.93],'BorderType','none');
        lblDesc = uilabel(pnlDesc,'Text','Click or drag on the surface to add to the selection.', ...
            'Position',[8 6 SPW-32 58],'FontName','Arial','FontSize',9, ...
            'FontColor',[0.30 0.32 0.34],'BackgroundColor',[0.90 0.91 0.93], ...
            'WordWrap','on');

        % -- Brush size slider (used by Paint/Eraser only) --
        yB = yDesc - 16 - 44;
        uilabel(sp,'Text','BRUSH SIZE  (Paint / Eraser)','Position',[10 yB+44 SPW-20 16], ...
            'FontName','Arial','FontSize',9,'FontWeight','bold', ...
            'FontColor',[0.45 0.62 0.88],'BackgroundColor',[0.95 0.95 0.96]);
        lblBrush = uilabel(sp,'Text','Small','Position',[10 yB+24 SPW-20 16], ...
            'FontName','Arial','FontSize',9,'FontColor',[0.30 0.32 0.34], ...
            'BackgroundColor',[0.95 0.95 0.96]);
        sldBrush = uislider(sp,'Limits',[1 5],'Value',2,'MajorTicks',[1 2 3 4 5], ...
            'MajorTickLabels',{'XS','S','M','L','XL'}, ...
            'Position',[12 yB+4 SPW-40 3], ...
            'ValueChangedFcn',@(s,~)setBrush(round(s.Value)));

        % -- Finish-shape button (used by Rectangle/Polygon/Circle) --
        yF = yB - 16 - 30;
        btnFinish = uibutton(sp,'push','Text','✔  Finish Shape','Position',[8 yF SPW-16 28], ...
            'BackgroundColor',[0.28 0.55 0.88],'FontColor',[1 1 1], ...
            'FontName','Arial','FontWeight','bold','FontSize',10,'Enable','off','Visible','off', ...
            'ButtonPushedFcn',@(~,~)finishShape());

        % -- Live stats --
        yS = yF - 12 - 50;
        pnlStats = uipanel(sp,'Position',[8 yS SPW-16 50], ...
            'BackgroundColor',[0.90 0.91 0.93],'BorderType','none');
        lblNSel = uilabel(pnlStats,'Text','0 vertices selected', ...
            'Position',[8 6 SPW-32 38],'FontName','Arial','FontSize',10, ...
            'FontColor',[0.30 0.32 0.34],'BackgroundColor',[0.90 0.91 0.93], ...
            'WordWrap','on');

        app.lg('ROI window open. Choose a tool: Paint, Eraser, Rectangle, Polygon, or Circle.');

        % ── shared state ──────────────────────────────────────────────────
        tool        = 'paint';        % 'paint'|'erase'|'rect'|'poly'|'circ'
        brushLevel  = 2;              % 1..5 -> XS..XL
        brushRadii  = [0.15 0.30 0.55 0.90 1.40];  % mm, tuned to typical duct scale
        painting    = false;
        in_verts    = logical([]);
        lastPaintPt = [];

        % Shape-drawing state (Rectangle / Polygon / Circle)
        shapePts3   = zeros(0,3);     % surface points clicked so far
        shapeActive = false;          % true while placing points for a shape
        dragStart3  = [];             % first corner / centre, for rect & circle

        % Precompute face centroids once (used for radius-based picking
        % around the exact clicked point, so a single click/drag covers
        % a small neighbourhood of faces, not just the one triangle hit).
        Fc3 = m.V(m.F(:,1),:) + m.V(m.F(:,2),:) + m.V(m.F(:,3),:);
        faceCentroids = Fc3 / 3;

        hSurf.ButtonDownFcn = @onSurfDown;
        rfig.WindowButtonUpFcn = @onUp;
        rfig.WindowButtonMotionFcn = @onDrag;

        setTool('paint');   % initialise status text / colours
        uiwait(rfig);

        % ── after done ────────────────────────────────────────────────────
        if ~ishandle(rfig); app.lg('ROI cancelled.'); return; end
        close(rfig);
        if isempty(in_verts); app.lg('ROI cancelled.'); return; end

        F    = m.F;
        in_f = in_verts(F(:,1)) & in_verts(F(:,2)) & in_verts(F(:,3));
        nsel = sum(in_verts);
        app.lg(sprintf('ROI: %d / %d vertices (%.1f%%)', ...
            nsel, nv, 100*nsel/nv));

        if sum(in_f) < 4
            app.lg('ROI too small — select a wider area.');
            uialert(app.UIFigure,'Too few triangles selected. Try a wider area.','ROI small');
            return;
        end

        try
            stats       = app.calcMetrics(m, in_verts);
            stats.label = sprintf('ROI (%s)', tool);
            app.Stats   = stats;
            app.fillCards(stats);
            app.drawHeat(m, stats, in_f);
            app.drawStat(stats);
            app.drawProf(m, stats);
            app.TabGroup.SelectedTab = app.TabGroup.Children(2);
            app.lg(sprintf('ROI done.  Ra=%.3f  Rq=%.3f  N=%d', ...
                stats.Ra, stats.Rq, nsel));
        catch ME
            app.lg(sprintf('ROI ERROR: %s', ME.message));
        end

        % ════════════════════════════════════════════════════════════════
        %  TOOL SWITCHING
        % ════════════════════════════════════════════════════════════════
        function setTool(t)
            tool = t;
            fn = fieldnames(toolBtns);
            for q = 1:numel(fn)
                key = fn{q};
                if strcmp(key,t)
                    toolBtns.(key).Value = true;
                    toolBtns.(key).BackgroundColor = toolColors.(key);
                else
                    toolBtns.(key).Value = false;
                    toolBtns.(key).BackgroundColor = [0.85 0.86 0.88];
                end
            end

            % Reset any in-progress shape when switching tools
            shapePts3   = zeros(0,3);
            shapeActive = false;
            clearShapePreview();

            isShapeTool = any(strcmp(t,{'rect','poly','circ'}));
            btnFinish.Visible = matlab.lang.OnOffSwitchState(isShapeTool);
            btnFinish.Enable  = 'off';
            sldBrush.Enable   = matlab.lang.OnOffSwitchState(~isShapeTool);

            switch t
                case 'paint'
                    lblStatus.Text = 'PAINT — click or drag on the surface to select.';
                    lblDesc.Text   = 'Click or drag on the surface to add to the selection.';
                case 'erase'
                    lblStatus.Text = 'ERASER — click or drag to remove from the selection.';
                    lblDesc.Text   = 'Click or drag on the surface to remove from the selection.';
                case 'rect'
                    lblStatus.Text = 'RECTANGLE — click one corner, then the opposite corner.';
                    lblDesc.Text   = 'Click two opposite corners directly on the surface to define a rectangular patch.';
                case 'poly'
                    lblStatus.Text = 'POLYGON — click points around the region, then Finish Shape.';
                    lblDesc.Text   = 'Click any number of points on the surface, then press Finish Shape to close the outline.';
                case 'circ'
                    lblStatus.Text = 'CIRCLE — click the centre, then click the edge to set radius.';
                    lblDesc.Text   = 'Click the centre point, then a second point on the surface to set how far the circle should reach.';
            end
            lblStatus.FontColor = [0.70 0.55 0.05];
        end

        function setBrush(lvl)
            brushLevel = lvl;
            names = {'Extra small','Small','Medium','Large','Extra large'};
            lblBrush.Text = names{lvl};
        end

        function clearAll()
            selFaceMask(:) = false;
            shapePts3   = zeros(0,3);
            shapeActive = false;
            clearShapePreview();
            refreshSelOverlay();
            lblNSel.Text = '0 vertices selected';
            btnAnalyse.Enable = 'off';
            btnFinish.Enable  = 'off';
        end

        % ════════════════════════════════════════════════════════════════
        %  SURFACE PICKING — shared by every tool. event.IntersectionPoint
        %  comes from MATLAB's own renderer (real depth-tested ray-pick),
        %  so it is always the actual visible point under the cursor —
        %  never the far/hidden wall.
        % ════════════════════════════════════════════════════════════════
        function onSurfDown(~,event)
            p3 = event.IntersectionPoint;
            switch tool
                case {'paint','erase'}
                    painting = true;
                    lastPaintPt = p3;
                    applyBrushAt(p3);
                case 'rect'
                    handleRectClick(p3);
                case 'poly'
                    handlePolyClick(p3);
                case 'circ'
                    handleCircClick(p3);
            end
        end

        function onDrag(~,~)
            if ~painting; return; end
            if ~any(strcmp(tool,{'paint','erase'})); return; end
            % While dragging, find an approximate continuation point by
            % nearest-vertex match in camera-projected 2D space, biased
            % toward vertices close in DEPTH to the last painted point —
            % this keeps the drag stroke on the same wall even near a
            % silhouette edge, where a purely 2D-nearest search could
            % otherwise jump to the far side.
            pt = ax.CurrentPoint;
            p3 = nearestSurfacePoint(pt(1,:));
            if ~isempty(p3)
                lastPaintPt = p3;
                applyBrushAt(p3);
            end
        end

        function onUp(~,~)
            painting = false;
        end

        function p3 = nearestSurfacePoint(queryPt)
            ct  = ax.CameraTarget; cp = ax.CameraPosition; cu = ax.CameraUpVector;
            fwd = ct-cp; fwd=fwd/norm(fwd);
            rgt = cross(fwd,cu); rgt=rgt/norm(rgt);
            upv = cross(rgt,fwd);
            d   = queryPt - ct;
            qx  = dot(d,rgt); qy = dot(d,upv);

            Vc  = m.V - ct;
            vx  = Vc*rgt'; vy = Vc*upv';
            dist2screen = (vx-qx).^2 + (vy-qy).^2;

            [~, sortIdx] = sort(dist2screen);
            poolN = min(12, numel(sortIdx));
            pool  = sortIdx(1:poolN);
            d3 = sum((m.V(pool,:) - lastPaintPt).^2, 2);
            [~, best] = min(d3);
            p3 = m.V(pool(best),:);
        end

        % ════════════════════════════════════════════════════════════════
        %  PAINT / ERASER — brush in real 3D surface distance
        % ════════════════════════════════════════════════════════════════
        function applyBrushAt(p3)
            r = brushRadii(brushLevel);
            d2 = sum((faceCentroids - p3).^2, 2);
            hitFaces = d2 <= r^2;
            if ~any(hitFaces); return; end

            if strcmp(tool,'paint')
                selFaceMask(hitFaces) = true;
            else
                selFaceMask(hitFaces) = false;
            end
            refreshSelOverlay();
        end

        % ════════════════════════════════════════════════════════════════
        %  RECTANGLE — two surface clicks define opposite corners. The
        %  rectangle is built directly in 3D using the camera's right/up
        %  basis at the moment of the first click, then every mesh face
        %  whose centroid falls within that 3D quad (projected onto the
        %  same right/up plane) is selected. Because both corners are
        %  real picked surface points, the rectangle always lies flush
        %  against the surface rather than floating in screen space.
        % ════════════════════════════════════════════════════════════════
        function handleRectClick(p3)
            if isempty(dragStart3)
                dragStart3 = p3;
                shapePts3 = p3;
                shapeActive = true;
                lblStatus.Text = 'RECTANGLE — now click the opposite corner.';
                drawShapeMarkers();
            else
                applyRectSelection(dragStart3, p3);
                dragStart3 = [];
                shapePts3 = zeros(0,3);
                shapeActive = false;
                clearShapePreview();
                lblStatus.Text = 'Rectangle applied. Click again for another, or Analyse ROI.';
            end
        end

        function applyRectSelection(c1, c2)
            [rgt,upv] = camBasis();
            centre = (c1+c2)/2;
            d  = faceCentroids - centre;
            fx = d*rgt'; fy = d*upv';
            half = (c2-c1);
            hx = abs(dot(half,rgt))/2; hy = abs(dot(half,upv))/2;
            hx = max(hx, 1e-6); hy = max(hy, 1e-6);
            hit = abs(fx) <= hx & abs(fy) <= hy;
            % Restrict to faces reasonably close in depth to the two
            % clicked points, so the rectangle does not reach through to
            % the opposite duct wall.
            fwdv = cross(rgt,upv);
            dz   = d*fwdv';
            depthRef = mean([dot(c1-centre,fwdv), dot(c2-centre,fwdv)]);
            depthTol = max(abs(dot(c2-c1,fwdv)), 0.3);
            hit = hit & abs(dz-depthRef) <= depthTol;
            if strcmp(tool,'rect')
                selFaceMask(hit) = true;
            end
            refreshSelOverlay();
        end

        % ════════════════════════════════════════════════════════════════
        %  POLYGON — click any number of surface points, Finish Shape to
        %  close it. Faces are selected if their centroid, projected onto
        %  the camera right/up plane at the time of finishing, falls
        %  inside the 2D polygon AND is within depth tolerance of the
        %  clicked points (same anti-tunnelling guard as Rectangle).
        % ════════════════════════════════════════════════════════════════
        function handlePolyClick(p3)
            shapePts3(end+1,:) = p3;
            shapeActive = true;
            drawShapeMarkers();
            drawShapeOutline();
            btnFinish.Enable = matlab.lang.OnOffSwitchState(size(shapePts3,1) >= 3);
            lblStatus.Text = sprintf('Polygon: %d point(s) placed. Click more or press Finish Shape.', ...
                size(shapePts3,1));
        end

        function finishShape()
            if strcmp(tool,'poly') && size(shapePts3,1) >= 3
                applyPolySelection(shapePts3);
            end
            shapePts3 = zeros(0,3);
            shapeActive = false;
            clearShapePreview();
            btnFinish.Enable = 'off';
            lblStatus.Text = 'Polygon applied. Click again for another, or Analyse ROI.';
        end

        function applyPolySelection(pts3)
            [rgt,upv] = camBasis();
            fwdv = cross(rgt,upv);
            centre = mean(pts3,1);
            d2d = pts3 - centre;
            px = d2d*rgt'; py = d2d*upv';

            dF = faceCentroids - centre;
            fx = dF*rgt'; fy = dF*upv'; fz = dF*fwdv';
            inPoly = inpolygon(fx, fy, px, py);

            ptsDepth = (pts3-centre)*fwdv';
            depthRef = mean(ptsDepth);
            depthTol = max(max(ptsDepth)-min(ptsDepth), 0.3);
            inDepth = abs(fz-depthRef) <= depthTol;

            hit = inPoly & inDepth;
            selFaceMask(hit) = true;
            refreshSelOverlay();
        end

        % ════════════════════════════════════════════════════════════════
        %  CIRCLE — first click = centre, second click = a point on the
        %  desired edge (sets the radius in real 3D distance from centre,
        %  not screen pixels, so it is consistent regardless of zoom).
        % ════════════════════════════════════════════════════════════════
        function handleCircClick(p3)
            if isempty(dragStart3)
                dragStart3 = p3;
                shapePts3 = p3;
                shapeActive = true;
                lblStatus.Text = 'CIRCLE — now click a point on the desired edge.';
                drawShapeMarkers();
            else
                applyCircSelection(dragStart3, p3);
                dragStart3 = [];
                shapePts3 = zeros(0,3);
                shapeActive = false;
                clearShapePreview();
                lblStatus.Text = 'Circle applied. Click again for another, or Analyse ROI.';
            end
        end

        function applyCircSelection(centre3, edge3)
            r = norm(edge3-centre3);
            if r < 1e-6; return; end
            d2 = sum((faceCentroids - centre3).^2, 2);
            hit = d2 <= r^2;
            selFaceMask(hit) = true;
            refreshSelOverlay();
        end

        % ── camera right/up basis, shared by rect/poly/circ math ─────────
        function [rgt,upv] = camBasis()
            ct  = ax.CameraTarget; cp = ax.CameraPosition; cu = ax.CameraUpVector;
            fwd = ct-cp; fwd = fwd/norm(fwd);
            rgt = cross(fwd,cu); rgt = rgt/norm(rgt);
            upv = cross(rgt,fwd);
        end

        % ── live preview drawing for rect/poly/circ ──────────────────────
        function drawShapeMarkers()
            hold(ax,'on');
            hm = plot3(ax, shapePts3(end,1), shapePts3(end,2), shapePts3(end,3), ...
                'o','Color',[1 0.9 0],'MarkerFaceColor',[1 0.9 0], ...
                'MarkerSize',10,'LineWidth',1.5);
            hMarkers(end+1) = hm;
            hold(ax,'off');
        end

        function drawShapeOutline()
            if size(shapePts3,1) > 1
                xs = [shapePts3(:,1); shapePts3(1,1)];
                ys = [shapePts3(:,2); shapePts3(1,2)];
                zs = [shapePts3(:,3); shapePts3(1,3)];
                set(hShapeLine,'XData',xs,'YData',ys,'ZData',zs);
            end
        end

        function clearShapePreview()
            for hh = hMarkers
                if ishandle(hh); delete(hh); end
            end
            hMarkers = gobjects(0);
            set(hShapeLine,'XData',NaN,'YData',NaN,'ZData',NaN);
        end

        function refreshSelOverlay()
            set(hSel,'Faces', m.F(selFaceMask,:));
            vSel = unique(m.F(selFaceMask,:));
            lblNSel.Text = sprintf('%d vertices selected', numel(vSel));
            btnAnalyse.Enable = matlab.lang.OnOffSwitchState(~isempty(vSel));
            drawnow limitrate;
        end

        % ════════════════════════════════════════════════════════════════
        %  FINAL ACTIONS
        % ════════════════════════════════════════════════════════════════
        function doAnalyse()
            vSel = unique(m.F(selFaceMask,:));
            if isempty(vSel)
                lblStatus.Text = 'Nothing selected yet.';
                lblStatus.FontColor = [1 0.6 0.2];
                return;
            end
            in_verts = false(nv,1);
            in_verts(vSel) = true;
            app.lg(sprintf('ROI confirmed: %d verts, %d faces.', ...
                numel(vSel), sum(selFaceMask)));
            uiresume(rfig);
        end

        function doCancel()
            in_verts = logical([]);
            uiresume(rfig);
        end

    end % cbROI

    function cbCSV(app)
        if ~isfield(app.Stats,'Ra')
            uialert(app.UIFigure,'Run analysis first.','No Results'); return;
        end
        od = app.EdiOut.Value;
        if ~exist(od,'dir'); mkdir(od); end
        s = app.Stats;
        T = table({s.label}', s.Ra, s.Rq, s.Rmax, s.Rt, s.Rp, s.Rv, ...
            s.Rsk, s.Rku, s.SV, s.R, s.Ao, s.As, s.Vol, s.nv, ...
            'VariableNames',{'Label','Ra_um','Rq_um','Rmax_um','Rt_um', ...
            'Rp_um','Rv_um','Rsk','Rku','SV_mm1','R_index', ...
            'Area_orig_mm2','Area_smooth_mm2','Vol_mm3','Voxels'});
        fout = fullfile(od,'roughness.csv');
        writetable(T,fout);
        app.lg(sprintf('CSV saved: %s',fout));
        uialert(app.UIFigure,fout,'Saved','Icon','success');
    end

    % ======================================================================
    %  ANALYSIS  — sparse Laplacian, no vertex loops
    % ======================================================================
    function mesh = runAnalysis(app, fpath)
        seg  = app.SpinSeg.Value;
        vox  = str2double(app.EdiVox.Value);
        nit  = app.SpinSmooth.Value;
        if isnan(vox)||vox<=0; vox=0.018; end

        tAll = tic;
        t0 = tic;
        app.lg('  Reading NRRD...');
        [vol,meta] = nrrd_read(fpath);
        if isfield(meta,'sp') && numel(meta.sp)>=3 && all(meta.sp>0)
            vs = abs(meta.sp(:)');
        else
            vs = repmat(vox,1,3);
        end
        app.lg(sprintf('  Voxel: %.4f x %.4f x %.4f mm  (%.1fs)', vs(1),vs(2),vs(3),toc(t0)));

        t0 = tic;
        app.lg('  Pre-processing mask...');
        mask = (vol == seg);
        if sum(mask(:))==0
            error('Label %d not found. Available: %s', seg, num2str(unique(vol(:))'));
        end
        app.lg(sprintf('    fill3d... (%d voxels before)', sum(mask(:))));
        tA = tic;
        mask = fill3d(mask, 5000);
        app.lg(sprintf('    fill3d done (%.1fs)', toc(tA)));

        tA = tic;
        CC   = bwconncomp(mask,26);
        app.lg(sprintf('    bwconncomp done, %d components (%.1fs)', CC.NumObjects, toc(tA)));

        np   = cellfun(@numel,CC.PixelIdxList);
        [~,ix] = max(np);
        m2   = false(size(mask));
        m2(CC.PixelIdxList{ix}) = true;

        tA = tic;
        mask = imopen(m2, strel('cuboid',[3 3 3]));
        app.lg(sprintf('    imopen done (%.1fs)', toc(tA)));
        app.lg(sprintf('  Voxels: %d  (mask stage total %.1fs)', sum(mask(:)), toc(t0)));

        t0 = tic;
        app.lg('  Building mesh...');
        tA = tic;
        ms       = smooth3(double(mask),'gaussian',5,1.0);
        app.lg(sprintf('    smooth3 done (%.1fs)', toc(tA)));
        tA = tic;
        [F,Vr]   = isosurface(ms,0.5);
        app.lg(sprintf('    isosurface done (%.1fs)', toc(tA)));
        V        = Vr;
        V(:,1)   = Vr(:,1)*vs(1);
        V(:,2)   = Vr(:,2)*vs(2);
        V(:,3)   = Vr(:,3)*vs(3);
        nv       = size(V,1);
        app.lg(sprintf('  Mesh: %d verts, %d triangles  (%.1fs)', nv, size(F,1), toc(t0)));

        % ── Sparse Laplacian smoothing — fast, no vertex loop ──────────────
        t0 = tic;
        app.lg(sprintf('  Laplacian smoothing %d iter (sparse)...', nit));
        ii = [F(:,1);F(:,1);F(:,2);F(:,2);F(:,3);F(:,3)];
        jj = [F(:,2);F(:,3);F(:,1);F(:,3);F(:,1);F(:,2)];
        A  = sparse(ii,jj,1,nv,nv);
        dg = full(sum(A,2)); dg(dg==0) = 1;
        L  = spdiags(1./dg,0,nv,nv) * A;    % row-normalised Laplacian
        Vs = V;
        for it = 1:nit
            Vs = L * Vs;                     % single sparse multiply per iter
        end
        app.lg(sprintf('  Laplacian done (%.1fs)', toc(t0)));

        r_um = sqrt(sum((V-Vs).^2,2)) * 1000;

        % Heightmaps — all three projections, FULLY VECTORIZED (no loops)
        t0 = tic;
        app.lg('  Building heightmaps (vectorised)...');
        [sx,sy,sz] = size(mask);

        % XY (top-down): for each (x,y), first non-zero z index
        [~, hmXY] = max(mask, [], 3);          % returns first max index along dim 3
        hmXY(~any(mask,3)) = NaN;              % NaN where no voxel exists at all
        hmXY = double(hmXY);

        % XZ (front view): for each (x,z), first non-zero y index
        maskXZ = permute(mask, [2 1 3]);       % move Y to dim 1 for "first along Y"
        [~, hmXZ] = max(maskXZ, [], 1);
        hmXZ = reshape(hmXZ, sx, sz);
        hmXZ(~any(maskXZ,1)) = NaN; %#ok<NASGU>
        hasXZ = squeeze(any(maskXZ,1));
        hmXZ(~hasXZ) = NaN;
        hmXZ = double(hmXZ);

        % YZ (side view): for each (y,z), first non-zero x index
        maskYZ = permute(mask, [1 2 3]);       % X already dim 1
        [~, hmYZ] = max(mask, [], 1);
        hmYZ = reshape(hmYZ, sy, sz);
        hasYZ = squeeze(any(mask,1));
        hmYZ(~hasYZ) = NaN;
        hmYZ = double(hmYZ);

        hmXY(hmXY<=1) = NaN; hmXZ(hmXZ<=1) = NaN; hmYZ(hmYZ<=1) = NaN;
        app.lg(sprintf('  Heightmaps done (%.1fs)', toc(t0)));
        app.lg(sprintf('  TOTAL analysis time: %.1fs', toc(tAll)));

        mesh.F    = F;
        mesh.V    = V;
        mesh.Vs   = Vs;
        mesh.r_um = r_um;
        mesh.vs   = vs;
        mesh.nvox = sum(mask(:));
        mesh.hmXY = hmXY;
        mesh.hmXZ = hmXZ;
        mesh.hmYZ = hmYZ;
    end

    % ======================================================================
    %  METRICS — works on any logical vertex selection
    % ======================================================================
    function s = calcMetrics(app, mesh, in_v)
        V   = mesh.V;  Vs = mesh.Vs;
        F   = mesh.F;  r  = mesh.r_um;
        nv  = size(V,1);
        in  = logical(in_v(:));

        if numel(in) ~= nv
            error('in_v length %d != vertex count %d', numel(in), nv);
        end

        % Face mask: ALL 3 vertices must be selected
        in_f = in(F(:,1)) & in(F(:,2)) & in(F(:,3));
        Fr   = F(in_f,:);

        if size(Fr,1) < 4
            error('No complete triangles in selection. Use a wider ROI.');
        end

        rv  = r(in);          % roughness of selected vertices

        % Face geometry
        e1  = V(Fr(:,2),:)-V(Fr(:,1),:);
        e2  = V(Fr(:,3),:)-V(Fr(:,1),:);
        cx  = cross(e1,e2,2);
        fa  = 0.5*sqrt(sum(cx.^2,2));         % original face areas

        e1s = Vs(Fr(:,2),:)-Vs(Fr(:,1),:);
        e2s = Vs(Fr(:,3),:)-Vs(Fr(:,1),:);
        fas = 0.5*sqrt(sum(cross(e1s,e2s,2).^2,2)); % smooth face areas

        Ao  = sum(fa);
        As  = sum(fas);
        Vol = abs(sum(dot(V(Fr(:,1),:),cx,2)/6));

        % Area-weighted roughness
        rf  = (r(Fr(:,1))+r(Fr(:,2))+r(Fr(:,3)))/3;
        At  = max(Ao,1e-12);
        Ra  = sum(fa.*rf) / At;
        Rq  = sqrt(sum(fa.*rf.^2) / At);
        Rp  = max(rf);
        Rv  = min(rv);
        Rt  = Rp + abs(Rv);
        Rmax= Rp;

        mu  = mean(rv); sg = std(rv);
        Rsk = mean((rv-mu).^3) / max(sg^3,1e-12);
        Rku = mean((rv-mu).^4) / max(sg^4,1e-12);

        SV  = Ao / max(Vol,1e-12);
        R   = (Ao-As) / max(As,1e-12);

        s.label = 'Full Model';
        s.Ao    = Ao;  s.As = As;  s.Vol = Vol;
        s.SV    = SV;  s.R  = R;
        s.Ra    = Ra;  s.Rq = Rq;  s.Rmax = Rmax;
        s.Rp    = Rp;  s.Rv = Rv;  s.Rt   = Rt;
        s.Rsk   = Rsk; s.Rku= Rku;
        s.r_um  = rv;
        s.in_f  = in_f;
        s.nv    = sum(in);
    end

    % ======================================================================
    %  PLOTS
    % ======================================================================
    function drawNorm(app, m)
        ax = app.Ax3D; cla(ax);
        patch(ax,'Faces',m.F,'Vertices',m.V, ...
            'FaceColor',[0.48 0.54 0.65],'EdgeColor','none');
        axis(ax,'equal','tight'); view(ax,45,30);
        lighting(ax,'gouraud'); camlight(ax,'headlight');
        xlabel(ax,'X (mm)','Color',[0.35 0.35 0.35]);
        ylabel(ax,'Y (mm)','Color',[0.35 0.35 0.35]);
        zlabel(ax,'Z (mm)','Color',[0.35 0.35 0.35]);
        title(ax,'3D Surface Model','Color',[0.10 0.10 0.10],'FontSize',11);
        grid(ax,'on'); ax.GridAlpha=0.15;
    end

    function drawHeat(app, m, s, in_f)
        ax = app.AxHeat; cla(ax);
        if isempty(in_f)
            patch(ax,'Faces',m.F,'Vertices',m.V,'FaceVertexCData',m.r_um, ...
                'FaceColor','interp','EdgeColor','none');
        else
            patch(ax,'Faces',m.F(~in_f,:),'Vertices',m.V, ...
                'FaceColor',[0.20 0.22 0.28],'EdgeColor','none','FaceAlpha',0.20);
            hold(ax,'on');
            patch(ax,'Faces',m.F(in_f,:),'Vertices',m.V,'FaceVertexCData',m.r_um, ...
                'FaceColor','interp','EdgeColor','none');
            hold(ax,'off');
        end
        colormap(ax,app.DropCmap.Value);
        clim(ax,[0 prctile(m.r_um,98)]);
        cb = colorbar(ax);
        cb.Color = [0.35 0.35 0.35];
        cb.Label.String = 'Roughness (um)';
        cb.Label.Color  = [0.35 0.35 0.35];
        axis(ax,'equal','tight'); view(ax,45,30);
        lighting(ax,'gouraud'); camlight(ax,'headlight');
        xlabel(ax,'X (mm)','Color',[0.35 0.35 0.35]);
        ylabel(ax,'Y (mm)','Color',[0.35 0.35 0.35]);
        zlabel(ax,'Z (mm)','Color',[0.35 0.35 0.35]);
        title(ax,sprintf('Roughness Heatmap  |  Ra=%.3f µm   Rq=%.3f µm',s.Ra,s.Rq), ...
            'Color',[0.10 0.10 0.10],'FontSize',10);
        grid(ax,'on'); ax.GridAlpha=0.15;
    end

    function drawStat(app, s)
        ax = app.AxStat; cla(ax);
        histogram(ax,s.r_um,60, ...
            'FaceColor',[0.28 0.54 0.88],'EdgeColor','none', ...
            'Normalization','probability');
        hold(ax,'on');
        xline(ax,s.Ra, 'r-', 'LineWidth',2.5,'Label',sprintf('Ra %.3f',s.Ra));
        xline(ax,s.Rq, 'g--','LineWidth',2,  'Label',sprintf('Rq %.3f',s.Rq));
        xline(ax,s.Rmax,'m:','LineWidth',1.8,'Label',sprintf('Rmax %.3f',s.Rmax));
        hold(ax,'off');
        xlabel(ax,'Roughness deviation from smooth surface (µm)', ...
            'Color',[0.35 0.35 0.35],'FontSize',10);
        ylabel(ax,'Probability','Color',[0.35 0.35 0.35],'FontSize',10);
        title(ax,sprintf('Distribution  |  Rsk=%.3f   Rku=%.3f',s.Rsk,s.Rku), ...
            'Color',[0.10 0.10 0.10],'FontSize',10);
        ax.FontSize=10; ax.XMinorTick='on'; ax.YMinorTick='on';
        ax.XAxis.Color=[0.35 0.35 0.35];
        ax.YAxis.Color=[0.35 0.35 0.35];
        grid(ax,'on'); ax.GridAlpha=0.22;
        legend(ax,{sprintf('Ra=%.3f µm',s.Ra), ...
                   sprintf('Rq=%.3f µm',s.Rq), ...
                   sprintf('Rmax=%.3f µm',s.Rmax)}, ...
            'TextColor',[0.20 0.20 0.20], ...
            'Color',[0.97 0.97 0.98],'FontSize',9,'Location','northeast');
    end

    function drawProf(app, m, s)
        ax = app.AxProf; cla(ax);
        % Use only vertices in the current selection
        in   = logical(s.in_f);
        Fr   = m.F(in,:);
        vidx = unique(Fr(:));
        Vsel = m.V(vidx,:);
        rsel = m.r_um(vidx);

        ext  = max(Vsel)-min(Vsel); [~,axi] = max(ext);
        lbx  = {'X','Y','Z'};
        pos  = Vsel(:,axi);
        mn   = min(pos); mx = max(pos);
        nb   = min(40, max(10, floor(numel(rsel)/300)));
        ed   = linspace(mn,mx,nb+1);
        bra  = zeros(1,nb); brq = zeros(1,nb); bp = zeros(1,nb);
        for b = 1:nb
            mk = pos>=ed(b) & pos<ed(b+1);
            if any(mk)
                bra(b) = mean(rsel(mk));
                brq(b) = sqrt(mean(rsel(mk).^2));
            end
            bp(b) = (ed(b)+ed(b+1))/2;
        end
        plot(ax,bp,bra,'Color',[0.28 0.54 0.88],'LineWidth',2, ...
            'Marker','o','MarkerSize',4,'MarkerFaceColor',[0.28 0.54 0.88], ...
            'DisplayName',sprintf('Local Ra  (global=%.3f µm)',s.Ra));
        hold(ax,'on');
        plot(ax,bp,brq,'Color',[0.90 0.40 0.28],'LineWidth',2, ...
            'LineStyle','--','Marker','s','MarkerSize',4, ...
            'DisplayName',sprintf('Local Rq  (global=%.3f µm)',s.Rq));
        yline(ax,s.Ra,'Color',[0.28 0.54 0.88],'LineStyle',':','LineWidth',1.5);
        yline(ax,s.Rq,'Color',[0.90 0.40 0.28],'LineStyle',':','LineWidth',1.5);
        hold(ax,'off');
        xlabel(ax,sprintf('%s-axis position along duct (mm)',lbx{axi}), ...
            'Color',[0.35 0.35 0.35],'FontSize',10);
        ylabel(ax,'Roughness (µm)','Color',[0.35 0.35 0.35],'FontSize',10);
        title(ax,sprintf('Roughness Profile  |  Ra=%.3f µm   Rq=%.3f µm', ...
            s.Ra,s.Rq),'Color',[0.10 0.10 0.10],'FontSize',10);
        ax.FontSize=10; ax.XMinorTick='on'; ax.YMinorTick='on';
        ax.XAxis.Color=[0.35 0.35 0.35]; ax.YAxis.Color=[0.35 0.35 0.35];
        grid(ax,'on'); ax.GridAlpha=0.22;
        legend(ax,'TextColor',[0.20 0.20 0.20], ...
            'Color',[0.97 0.97 0.98],'FontSize',9,'Location','best');
    end

    function drawHM(app, m)
        vs = m.vs;
        function doHM(ax,hm,sc,cm,ttl,xl,yl)
            cla(ax);
            imagesc(ax,hm.*sc);
            colormap(ax,cm);
            set(ax,'YDir','normal');
            axis(ax,'equal','tight');
            cb = colorbar(ax);
            cb.Color = [0.35 0.35 0.35];
            cb.Label.String = 'Height (µm)';
            cb.Label.Color  = [0.35 0.35 0.35];
            title(ax,ttl,'Color',[0.10 0.10 0.10],'FontSize',10);
            xlabel(ax,xl,'Color',[0.35 0.35 0.35],'FontSize',9);
            ylabel(ax,yl,'Color',[0.35 0.35 0.35],'FontSize',9);
            ax.FontSize=9;
            ax.XAxis.Color=[0.35 0.35 0.35];
            ax.YAxis.Color=[0.35 0.35 0.35];
        end
        doHM(app.AxH1,m.hmXY,vs(3)*1000,'gray', ...
            'XY — top-down  (Z depth)','Y pixels','X pixels');
        doHM(app.AxH2,m.hmXZ,vs(2)*1000,'parula', ...
            'XZ — front  (Y depth)','Z pixels','X pixels');
        doHM(app.AxH3,m.hmYZ,vs(1)*1000,'hot', ...
            'YZ — side  (X depth)','Z pixels','Y pixels');
    end

    % ── Metric cards ─────────────────────────────────────────────────────
    function fillCards(app, s)
        vals = {s.Ra,s.Rq,s.Rmax,s.Rt,s.Rsk,s.Rku, ...
                s.SV,s.R,s.Ao,s.Vol,s.As,s.nv,s.Rp,s.Rv};
        fmts = {'%.3f','%.3f','%.3f','%.3f','%.3f','%.3f', ...
                '%.4f','%.4f','%.1f','%.3f','%.1f','%d','%.3f','%.3f'};
        for k = 1:14
            app.Cards{k}.Text = sprintf(fmts{k}, vals{k});
        end
    end

    % ── Log ──────────────────────────────────────────────────────────────
    function lg(app, msg)
        ts  = datestr(now,'HH:MM:SS');
        cur = app.TxtLog.Value;
        if ischar(cur); cur = {cur}; end
        app.TxtLog.Value = [cur; {sprintf('[%s] %s',ts,msg)}];
        scroll(app.TxtLog,'bottom');
        drawnow;
    end

    end % methods private

    % ======================================================================
    methods (Access = public)
        function app = DuctRoughnessApp
            app.FilePath = '';
            app.Mesh     = struct();
            app.Stats    = struct();
            build(app);
            registerApp(app,app.UIFigure);
            if nargout==0; clear app; end
        end
        function delete(app)
            delete(app.UIFigure);
        end
    end
end

% ==========================================================================
%  STANDALONE HELPERS  (outside the class)
% ==========================================================================

function out = ternary(cond, a, b)
if cond
    out = a;
else
    out = b;
end
end

function mo = fill3d(mi,mx)
inv = ~mi;
CC  = bwconncomp(inv,6);
mo  = mi;
for c = 1:CC.NumObjects
    if numel(CC.PixelIdxList{c}) <= mx
        mo(CC.PixelIdxList{c}) = true;
    end
end
end

function [data,meta] = nrrd_read(filename)
fid = fopen(filename,'rb');
if fid==-1; error('Cannot open: %s',filename); end
meta = struct(); meta.sp = [];
while true
    line = fgetl(fid);
    if ~ischar(line); break; end
    line = strtrim(line);
    if isempty(line); break; end
    col = strfind(line,':');
    if isempty(col); continue; end
    key = lower(strtrim(line(1:col(1)-1)));
    val = strtrim(line(col(1)+1:end));
    switch key
        case 'type';     meta.type = val;
        case 'sizes';    meta.sizes= str2num(val); %#ok<ST2NM>
        case 'encoding'; meta.enc  = lower(val);
        case 'spacings'; meta.sp   = str2num(val); %#ok<ST2NM>
        case 'space directions'
            nums = sscanf(strrep(strrep(val,'(',' '),')',' '),'%f');
            if numel(nums)>=9
                meta.sp = abs([nums(1) nums(5) nums(9)]);
            end
    end
end
mt = 'uint8';
known = struct('uint8','uint8','uchar','uint8','int16','int16', ...
    'short','int16','uint16','uint16','float','single', ...
    'double','double','int32','int32');
if isfield(meta,'type') && isfield(known,strrep(lower(meta.type),' ','_'))
    mt = known.(strrep(lower(meta.type),' ','_'));
end
enc = 'raw';
if isfield(meta,'enc'); enc = meta.enc; end
if strcmp(enc,'gzip') || strcmp(enc,'gz')
    raw = fread(fid,Inf,'uint8=>uint8'); fclose(fid);
    tg  = [tempname '.gz'];
    f2  = fopen(tg,'wb'); fwrite(f2,raw,'uint8'); fclose(f2);
    of  = gunzip(tg,fileparts(tg)); delete(tg);
    f3  = fopen(of{1},'rb');
    rd  = fread(f3,Inf,[mt '=>' mt]); fclose(f3); delete(of{1});
else
    rd = fread(fid,Inf,[mt '=>' mt]); fclose(fid);
end
if ~isfield(meta,'sizes') || isempty(meta.sizes); data=rd; return; end
sz = meta.sizes(:)';
ex = prod(sz);
if numel(rd)<ex; rd(end+1:ex)=0; end
rd = rd(1:ex);
if numel(sz)==4
    v4 = reshape(rd,sz);
    v3 = zeros(sz(2),sz(3),sz(4),'uint8');
    for L = 1:sz(1)
        sl = squeeze(v4(L,:,:,:));
        v3(sl>0) = L;
    end
    data = v3;
else
    data = reshape(rd,sz);
end
end
