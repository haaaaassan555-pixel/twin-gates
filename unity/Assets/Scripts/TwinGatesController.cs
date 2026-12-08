// Twin Gates — Unity Controller (Production v1)
// Drives TwinGatesGame.cs from a Unity scene.
// Setup in the Unity Editor (see PRODUCTION.md):
//  1. Create a Canvas with a 7x7 GridLayoutGroup of Button cells.
//  2. Add this script to an empty GameObject "GameController".
//  3. Drag the 49 cell Buttons into Cells (row-major: row 0 top .. row 6 bottom),
//     the status Text into StatusText, the two score Texts, and the
//     Wall / Confirm / Cancel buttons.
//  4. Press Play. Human = Teal (bottom, fox). AI = Gold (top, wolf).
// Human flow: tap a glowing cell to move, or tap "حاجز" then tap a groove
// cell, choose أفقي/عمودي, then "تأكيد". AI answers after 0.7s.

using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;

namespace TwinGates
{
    public class TwinGatesController : MonoBehaviour
    {
        [Header("Board (49 buttons, row-major)")]
        public Button[] Cells = new Button[49];

        [Header("UI")]
        public Text StatusText;
        public Text TealScoreText;
        public Text GoldScoreText;
        public Text TealWallsText;
        public Text GoldWallsText;
        public Text TimerText;
        public Button WallButton;
        public Button ConfirmWallButton;
        public Button CancelWallButton;
        public Button HorizontalToggleButton;

        [Header("Settings")]
        public int AiDifficulty = 1; // 0 سهل، 1 متوسط، 2 صعب
        public float AiDelay = 0.7f;
        public float TurnSeconds = 90f;

        TwinGatesGame game = new TwinGatesGame();
        bool wallMode;
        Wall? pendingWall;
        bool pendingHorizontal = true;
        float timeLeft;
        bool aiThinking;

        // Cell colours (dark green board theme)
        readonly Color normalCell = new Color(0.16f, 0.35f, 0.22f);
        readonly Color moveCell = new Color(0.95f, 0.80f, 0.25f);   // gold glow
        readonly Color tealCell = new Color(0.10f, 0.55f, 0.55f);
        readonly Color goldCell = new Color(0.75f, 0.55f, 0.15f);
        readonly Color starCell = new Color(0.95f, 0.75f, 0.15f);
        readonly Color gateCell = new Color(0.55f, 0.25f, 0.75f);
        readonly Color wallPreviewOk = new Color(0.20f, 0.80f, 0.30f);
        readonly Color wallPreviewBad = new Color(0.85f, 0.20f, 0.20f);

        void Start()
        {
            for (int i = 0; i < Cells.Length; i++)
            {
                int idx = i;
                Cells[i].onClick.AddListener(() => OnCellTapped(idx / 7, idx % 7));
            }
            if (WallButton != null) WallButton.onClick.AddListener(ToggleWallMode);
            if (ConfirmWallButton != null) ConfirmWallButton.onClick.AddListener(ConfirmWall);
            if (CancelWallButton != null) CancelWallButton.onClick.AddListener(CancelWall);
            if (HorizontalToggleButton != null) HorizontalToggleButton.onClick.AddListener(() =>
            {
                pendingHorizontal = !pendingHorizontal;
                if (pendingWall.HasValue)
                    pendingWall = new Wall(pendingWall.Value.r, pendingWall.Value.c, pendingHorizontal);
                RefreshBoard();
            });
            timeLeft = TurnSeconds;
            RefreshBoard();
        }

        void Update()
        {
            if (game.Winner != null || aiThinking) return;
            timeLeft -= Time.deltaTime;
            if (TimerText != null)
                TimerText.text = string.Format("{0:00}:{1:00}", (int)timeLeft / 60, (int)timeLeft % 60);
            if (timeLeft <= 0f)
            {
                game.PassTurn();
                timeLeft = TurnSeconds;
                wallMode = false; pendingWall = null;
                RefreshBoard();
                MaybeAiMove();
            }
        }

        void OnCellTapped(int r, int c)
        {
            if (game.Winner != null || game.Turn != Player.Teal || aiThinking) return;
            var pos = new Pos(r, c);
            if (wallMode)
            {
                var w = new Wall(r, c, pendingHorizontal);
                string err = game.WallError(w);
                pendingWall = w;
                if (StatusText != null) StatusText.text = err ?? "اضغط تأكيد لوضع الحاجز";
                RefreshBoard();
                return;
            }
            if (game.ApplyMove(pos))
            {
                timeLeft = TurnSeconds;
                RefreshBoard();
                MaybeAiMove();
            }
            else if (StatusText != null) StatusText.text = game.Message;
        }

        void ToggleWallMode()
        {
            if (game.Winner != null || game.Turn != Player.Teal || aiThinking) return;
            wallMode = !wallMode;
            pendingWall = null;
            if (StatusText != null)
                StatusText.text = wallMode ? "المس مربعاً لبدء الحاجز الخشبي" : "المس مربعاً مضيئاً للتحرك";
            RefreshBoard();
        }

        void ConfirmWall()
        {
            if (!pendingWall.HasValue) return;
            if (game.ApplyWall(pendingWall.Value))
            {
                wallMode = false; pendingWall = null;
                timeLeft = TurnSeconds;
                RefreshBoard();
                MaybeAiMove();
            }
            else if (StatusText != null) StatusText.text = game.Message;
        }

        void CancelWall()
        {
            wallMode = false; pendingWall = null;
            RefreshBoard();
        }

        void MaybeAiMove()
        {
            if (game.Winner == null && game.Turn == Player.Gold)
                StartCoroutine(AiMoveRoutine());
        }

        IEnumerator AiMoveRoutine()
        {
            aiThinking = true;
            yield return new WaitForSeconds(AiDelay);
            var action = game.ChooseAiAction(AiDifficulty);
            if (action != null) game.ApplyAction(action);
            timeLeft = TurnSeconds;
            aiThinking = false;
            RefreshBoard();
        }

        void RefreshBoard()
        {
            var moves = new HashSet<Pos>(game.LegalMoves(Player.Teal));
            for (int r = 0; r < 7; r++)
                for (int c = 0; c < 7; c++)
                {
                    var btn = Cells[r * 7 + c];
                    var img = btn.GetComponent<Image>();
                    var pos = new Pos(r, c);
                    Color col = normalCell;
                    if (game.Teal == pos) col = tealCell;
                    else if (game.Gold == pos) col = goldCell;
                    else if (game.Stars.Contains(pos)) col = starCell;
                    else if (game.Gates.Contains(pos)) col = gateCell;
                    else if (!wallMode && game.Turn == Player.Teal && moves.Contains(pos)) col = moveCell;
                    if (pendingWall.HasValue)
                    {
                        var w = pendingWall.Value;
                        bool covers = w.horizontal
                            ? (r == w.r + 1 && (c == w.c || c == w.c + 1))
                            : (c == w.c + 1 && (r == w.r || r == w.r + 1));
                        if (covers) col = game.WallError(w) == null ? wallPreviewOk : wallPreviewBad;
                    }
                    if (img != null) img.color = col;
                }
            if (StatusText != null && string.IsNullOrEmpty(game.Message))
                StatusText.text = game.Turn == Player.Teal ? "دورك الآن" : "دور الذئب…";
            else if (StatusText != null && !string.IsNullOrEmpty(game.Message))
                StatusText.text = game.Message;
            if (TealScoreText != null) TealScoreText.text = game.TealScore.ToString();
            if (GoldScoreText != null) GoldScoreText.text = game.GoldScore.ToString();
            if (TealWallsText != null) TealWallsText.text = "🧱 " + game.TealWalls;
            if (GoldWallsText != null) GoldWallsText.text = "🧱 " + game.GoldWalls;
            if (ConfirmWallButton != null) ConfirmWallButton.gameObject.SetActive(pendingWall.HasValue);
            if (CancelWallButton != null) CancelWallButton.gameObject.SetActive(wallMode);
            if (HorizontalToggleButton != null) HorizontalToggleButton.gameObject.SetActive(wallMode);
        }
    }
}
